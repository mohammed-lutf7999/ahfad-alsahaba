import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/cms_models.dart';
import '../../models/conquest/conquest_chapters_catalog.dart';
import '../../models/conquest/conquest_models.dart';
import '../../models/question_model.dart';
import '../cms_cache_service.dart';
import '../profile_service.dart';
import '../question_service.dart';

typedef ConquestRpcInvoker = Future<dynamic> Function(
  String functionName,
  Map<String, dynamic> params,
);

/// Local-first, anti-inflation Conquest Campaign service for Plan 13 v2.
///
/// - Hydrates in ~0ms from `SharedPreferences` per active profile (zero network
///   requests while browsing the map).
/// - Enforces strict progression gates (sequential stages; Chapter `N+1` requires
///   Chapter `N` Boss 10 cleared + `>= 18/30` stars) and `024` CMS availability
///   (`open` / `coming_soon` / `hidden`).
/// - Credits real `PlayerProfile` coins, XP (`addScore`), titles, scrolls & frames
///   via `GREATEST` + `Set Union` with zero coin inflation on 3★ replays.
/// - Queues background RPC sync (`025b`) with a **Graceful Pending Queue** when
///   offline or before `025b` is deployed live (`PGRST202` / `42883`).
class ConquestCampaignService extends ChangeNotifier {
  static final ConquestCampaignService instance =
      ConquestCampaignService._internal();

  ConquestCampaignService._internal();

  static const String _prefsPrefix = 'conquest_campaign_progress_v1_';

  ConquestProgress _progress = ConquestProgress.initial();
  String? _loadedProfileId;
  bool _initialized = false;
  bool _cloudRpcUnavailable = false;
  bool _isFlushingQueue = false;

  @visibleForTesting
  ConquestRpcInvoker? rpcInvokerOverride;

  ConquestProgress get progress => _progress;
  bool get isInitialized => _initialized;
  bool get cloudRpcUnavailable => _cloudRpcUnavailable;

  @visibleForTesting
  void resetForTesting() {
    _progress = ConquestProgress.initial();
    _loadedProfileId = null;
    _initialized = false;
    _cloudRpcUnavailable = false;
    _isFlushingQueue = false;
    rpcInvokerOverride = null;
    notifyListeners();
  }

  /// Returns `true` when Supabase reports that `025b` Conquest RPCs are not
  /// yet deployed live (`PGRST202` / PostgreSQL `42883`).
  @visibleForTesting
  static bool isConquestRpcMissingError(Object error) {
    if (error is PostgrestException) {
      return error.code == 'PGRST202' || error.code == '42883';
    }
    final msg = error.toString();
    return msg.contains('PGRST202') || msg.contains('42883');
  }

  String _currentProfileKey() {
    final id = ProfileService.instance.activeProfile?.id ?? 'guest';
    return '$_prefsPrefix$id';
  }

  /// Hydrates conquest progress locally in ~0ms (no network calls).
  Future<void> init({bool forceReload = false}) async {
    final profileId = ProfileService.instance.activeProfile?.id ?? 'guest';
    if (_initialized && !forceReload && _loadedProfileId == profileId) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefsPrefix$profileId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _progress = ConquestProgress.fromJson(map);
      } catch (e) {
        debugPrint('ConquestCampaignService decode notice: $e');
        _progress = ConquestProgress.initial();
      }
    } else {
      _progress = ConquestProgress.initial();
    }
    _loadedProfileId = profileId;
    _initialized = true;
    notifyListeners();
  }

  Future<void> _persistLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentProfileKey(), jsonEncode(_progress.toJson()));
  }

  /// Evaluates chapter availability from `024` CMS (`open` / `coming_soon` / `hidden`).
  CategoryAvailabilityStatus getChapterAvailability(int chapterId) {
    final catId = 'campaign_ch$chapterId';
    return CmsCacheService.instance.getCategoryAvailability(catId);
  }

  /// Optional teaser message when a chapter is marked `coming_soon` in CMS.
  String getChapterComingSoonMessage(int chapterId) {
    final catId = 'campaign_ch$chapterId';
    final msg = CmsCacheService.instance.getCategoryComingSoonMessage(catId);
    if (msg.isNotEmpty) return msg;
    return 'قريباً ⏳ — تُجهّز رايات هذا الفصل التاريخي الآن';
  }

  /// Whether a specific stage is marked `hidden` in `024` CMS.
  bool isStageHidden(int chapterId, int stageNumber) {
    return CmsCacheService.instance.isLevelHidden(
      'campaign_ch$chapterId',
      stageNumber,
    );
  }

  /// Whether a specific stage is marked `coming_soon` in `024` CMS.
  bool isStageComingSoon(int chapterId, int stageNumber) {
    final chAvail = getChapterAvailability(chapterId);
    if (chAvail == CategoryAvailabilityStatus.comingSoon) return true;
    return CmsCacheService.instance.isLevelComingSoon(
      'campaign_ch$chapterId',
      stageNumber,
    );
  }

  /// Returns `true` if [chapterId] (`1..4`) is unlocked by player progression.
  bool isChapterUnlocked(int chapterId) {
    if (chapterId <= 1) return true;
    if (chapterId > 4) return false;
    final prevBossStars = _progress.starsForStage(chapterId - 1, 10);
    final prevChapterStars = _progress.starsInChapter(chapterId - 1);
    return prevBossStars >= 1 &&
        prevChapterStars >= ConquestProgress.minStarsToUnlockNextChapter;
  }

  /// Returns how many more stars are needed in `chapterId - 1` to unlock [chapterId].
  int starsRemainingToUnlockChapter(int chapterId) {
    if (chapterId <= 1) return 0;
    final current = _progress.starsInChapter(chapterId - 1);
    final diff = ConquestProgress.minStarsToUnlockNextChapter - current;
    return diff > 0 ? diff : 0;
  }

  /// Returns `true` if stage `(chapterId, stageNumber)` is unlocked to play.
  /// Automatically skips `hidden` stages so players never hit a dead end.
  bool isStageUnlocked(int chapterId, int stageNumber) {
    if (!isChapterUnlocked(chapterId)) return false;
    if (getChapterAvailability(chapterId) != CategoryAvailabilityStatus.open) {
      return false;
    }
    if (isStageHidden(chapterId, stageNumber) ||
        isStageComingSoon(chapterId, stageNumber)) {
      return false;
    }
    if (stageNumber <= 1) return true;

    for (var prev = stageNumber - 1; prev >= 1; prev--) {
      if (isStageHidden(chapterId, prev)) continue;
      return _progress.starsForStage(chapterId, prev) >= 1;
    }
    return true;
  }

  /// Returns the player's current frontier stage (the first unlocked uncompleted
  /// stage, or the latest unlocked stage if all playable stages are cleared).
  ConquestStage resolveActiveStage() {
    ConquestStage fallback = ConquestChaptersCatalog.chapters.first.stages.first;
    for (final ch in ConquestChaptersCatalog.chapters) {
      if (getChapterAvailability(ch.id) != CategoryAvailabilityStatus.open) {
        continue;
      }
      if (!isChapterUnlocked(ch.id)) break;
      for (final stage in ch.stages) {
        if (isStageHidden(ch.id, stage.stageNumber) ||
            isStageComingSoon(ch.id, stage.stageNumber)) {
          continue;
        }
        if (isStageUnlocked(ch.id, stage.stageNumber)) {
          fallback = stage;
          if (_progress.starsForStage(ch.id, stage.stageNumber) == 0) {
            return stage;
          }
        }
      }
    }
    return fallback;
  }

  /// Loads historical questions for `(chapterId, stageNumber)` through
  /// `QuestionService` (automatically merging `campaign_ch1.json`, `023` Gzip
  /// CDN packs, and `024` dynamic overrides & hidden-question rules).
  Future<List<Question>> loadQuestionsForStage(
    int chapterId,
    int stageNumber,
  ) async {
    final stage = ConquestChaptersCatalog.stageById(chapterId, stageNumber);
    final expected = stage?.expectedQuestionCount ?? 6;
    final categoryId = 'campaign_ch$chapterId';
    final loaded = await QuestionService().loadQuestions(
      categoryId: categoryId,
      levelNumber: stageNumber,
    );
    if (loaded.isEmpty) return const [];
    if (loaded.length <= expected) return loaded;
    return loaded.take(expected).toList();
  }

  /// Computes earned stars (`0..3`) strictly matching server thresholds:
  /// `100% -> 3★`, `>= 80% -> 2★`, `>= 60% -> 1★`, `< 60% -> 0★`.
  static int computeStars({
    required int correctCount,
    required int totalQuestions,
    bool bossShieldsDepleted = false,
  }) {
    if (bossShieldsDepleted || totalQuestions <= 0) return 0;
    final ratio = correctCount / totalQuestions;
    if (ratio >= 0.999) return 3;
    if (ratio >= 0.80) return 2;
    if (ratio >= 0.60) return 1;
    return 0;
  }

  /// Records a completed stage attempt, enforces anti-inflation coin rules,
  /// credits `PlayerProfile`, persists locally, and queues background RPC sync.
  Future<ConquestStageOutcome> recordStageResult({
    required int chapterId,
    required int stageNumber,
    required int correctCount,
    required int totalQuestions,
    required int score,
    bool bossShieldsDepleted = false,
  }) async {
    await init();

    final stage = ConquestChaptersCatalog.stageById(chapterId, stageNumber);
    final chapter = ConquestChaptersCatalog.chapterById(chapterId);
    final isBoss = stage?.isBoss ?? (stageNumber == 5 || stageNumber == 10);

    final starsEarned = computeStars(
      correctCount: correctCount,
      totalQuestions: totalQuestions,
      bossShieldsDepleted: bossShieldsDepleted,
    );
    final passed = starsEarned >= 1;
    final key = '${chapterId}_$stageNumber';
    final prevStars = _progress.starsForStage(chapterId, stageNumber);
    final prevBestScore = _progress.bestScoreForStage(chapterId, stageNumber);
    final prevHighestChapter = _progress.highestChapterUnlocked;

    // Anti-inflation reward calculation matching 025b_conquest_campaign_rpcs.sql:
    var coinsAwarded = 0;
    if (passed) {
      if (prevStars == 0) {
        if (isBoss) {
          coinsAwarded = starsEarned == 3
              ? 150
              : starsEarned == 2
                  ? 110
                  : 80;
        } else {
          coinsAwarded = starsEarned == 3
              ? 100
              : starsEarned == 2
                  ? 75
                  : 50;
        }
      } else if (prevStars < 3 && starsEarned == 3) {
        coinsAwarded = 30;
      }
    }

    final bestStars = starsEarned > prevStars ? starsEarned : prevStars;
    final bestScore = score > prevBestScore ? score : prevBestScore;
    final scoreAdded = passed && bestScore > prevBestScore
        ? (bestScore - prevBestScore)
        : 0;

    final updatedStars = Map<String, int>.from(_progress.stageStars);
    final updatedScores = Map<String, int>.from(_progress.stageBestScores);
    if (bestStars > 0) updatedStars[key] = bestStars;
    if (bestScore > 0) updatedScores[key] = bestScore;

    final updatedTitles = Set<String>.from(_progress.unlockedTitles);
    final updatedScrolls = Set<String>.from(_progress.unlockedScrolls);
    final updatedFrames = Set<String>.from(_progress.unlockedFrames);

    String? newlyUnlockedTitle;
    String? newlyUnlockedScroll;
    String? newlyUnlockedFrame;

    if (passed && stage != null && stage.isBoss) {
      if (stage.bossTitleId != null &&
          updatedTitles.add(stage.bossTitleId!)) {
        newlyUnlockedTitle = stage.bossTitleName ?? stage.bossTitleId;
      }
      if (stage.bossScrollId != null &&
          updatedScrolls.add(stage.bossScrollId!)) {
        newlyUnlockedScroll = stage.bossScrollTitle ?? stage.bossScrollId;
      }
    }

    // Check 30/30 full chapter star mastery for chapter cosmetic frame
    var chStarsAfter = 0;
    for (var s = 1; s <= 10; s++) {
      chStarsAfter += updatedStars['${chapterId}_$s'] ?? 0;
    }
    if (chStarsAfter >= 30 && updatedFrames.add(chapter.chapterFrameId)) {
      newlyUnlockedFrame = chapter.chapterFrameName;
    }

    // Check if next chapter just unlocked (Boss 10 + >= 18 stars)
    var newHighest = prevHighestChapter;
    int? newlyUnlockedChapter;
    if (chapterId < 4 &&
        (updatedStars['${chapterId}_10'] ?? 0) >= 1 &&
        chStarsAfter >= ConquestProgress.minStarsToUnlockNextChapter &&
        chapterId + 1 > newHighest) {
      newHighest = chapterId + 1;
      newlyUnlockedChapter = newHighest;
    }

    final eventId =
        'ev_${chapterId}_${stageNumber}_${DateTime.now().microsecondsSinceEpoch}';
    final updatedPending = List<PendingStageEvent>.from(
      _progress.pendingStageEvents,
    );
    if (passed) {
      updatedPending.add(
        PendingStageEvent(
          eventId: eventId,
          chapterId: chapterId,
          stageNumber: stageNumber,
          stars: starsEarned,
          score: score,
        ),
      );
    }

    _progress = _progress.copyWith(
      highestChapterUnlocked: newHighest,
      stageStars: updatedStars,
      stageBestScores: updatedScores,
      unlockedTitles: updatedTitles,
      unlockedScrolls: updatedScrolls,
      unlockedFrames: updatedFrames,
      pendingStageEvents: updatedPending,
    );

    // Apply real economy & profile updates immediately (Zero Data Loss rule)
    final profile = ProfileService.instance.activeProfile;
    if (profile != null && passed) {
      if (coinsAwarded > 0) {
        profile.coins += coinsAwarded;
      }
      if (scoreAdded > 0) {
        profile.addScore(scoreAdded);
      }
      final mergedInventory = <String>{
        ...profile.unlockedItemIds,
        ...updatedTitles,
        ...updatedFrames,
      };
      profile.unlockedItemIds = mergedInventory.toList();
      unawaited(ProfileService.instance.saveActiveProfileAndSync());
    }

    await _persistLocal();
    notifyListeners();

    if (passed) {
      unawaited(flushPendingSync());
    }

    return ConquestStageOutcome(
      chapterId: chapterId,
      stageNumber: stageNumber,
      starsEarned: starsEarned,
      bestStars: bestStars,
      coinsAwarded: coinsAwarded,
      scoreAdded: scoreAdded,
      isFirstClear: passed && prevStars == 0,
      passed: passed,
      newlyUnlockedTitle: newlyUnlockedTitle,
      newlyUnlockedScroll: newlyUnlockedScroll,
      newlyUnlockedFrame: newlyUnlockedFrame,
      newlyUnlockedChapter: newlyUnlockedChapter,
    );
  }

  /// Claims a one-time treasure chest on stages `4` (`250`), `7` (`350`), or `10` (`500`).
  Future<ConquestChestOutcome> claimChest(
    int chapterId,
    int stageNumber,
  ) async {
    await init();
    final stage = ConquestChaptersCatalog.stageById(chapterId, stageNumber);
    if (stage == null || !stage.hasChest) {
      return const ConquestChestOutcome(
        success: false,
        message: 'لا يوجد صندوق كنز في هذه المرحلة',
      );
    }
    if (_progress.starsForStage(chapterId, stageNumber) < 1) {
      return const ConquestChestOutcome(
        success: false,
        message: 'أكمل المرحلة بنجمة واحدة على الأقل لفتح الصندوق',
      );
    }
    final key = stage.stageKey;
    if (_progress.isChestClaimed(chapterId, stageNumber)) {
      return const ConquestChestOutcome(
        success: false,
        alreadyClaimed: true,
        message: 'تم استلام هذا الصندوق مسبقاً',
      );
    }

    final updatedChests = Set<String>.from(_progress.claimedChests)..add(key);
    final updatedPendingChests = List<PendingChestClaim>.from(
      _progress.pendingChestClaims,
    )..add(PendingChestClaim(chapterId: chapterId, stageNumber: stageNumber));

    _progress = _progress.copyWith(
      claimedChests: updatedChests,
      pendingChestClaims: updatedPendingChests,
    );

    final profile = ProfileService.instance.activeProfile;
    if (profile != null) {
      profile.coins += stage.chestCoins;
      unawaited(ProfileService.instance.saveActiveProfileAndSync());
    }

    await _persistLocal();
    notifyListeners();
    unawaited(flushPendingSync());

    return ConquestChestOutcome(
      success: true,
      coinsAwarded: stage.chestCoins,
      message: 'تم فتح صندوق الفتح! +${stage.chestCoins} عملة ذهبية',
    );
  }

  /// Flushes any queued stage completions or chest claims to Supabase (`025b`).
  ///
  /// When `025b` is not yet deployed live (`PGRST202` / `42883`), marks
  /// [cloudRpcUnavailable] silently and retains the queue intact for Gate 4.
  Future<void> flushPendingSync() async {
    if (_isFlushingQueue || _cloudRpcUnavailable || !_progress.hasPendingSync) {
      return;
    }

    final invoker = _resolveRpcInvoker();
    if (invoker == null) return;

    _isFlushingQueue = true;
    try {
      final remainingEvents = <PendingStageEvent>[];
      for (final ev in _progress.pendingStageEvents) {
        if (_cloudRpcUnavailable) {
          remainingEvents.add(ev);
          continue;
        }
        try {
          await invoker('record_conquest_stage_result', {
            'p_chapter_id': ev.chapterId,
            'p_stage_number': ev.stageNumber,
            'p_stars': ev.stars,
            'p_score': ev.score,
            'p_client_event_id': ev.eventId,
          });
        } catch (e) {
          if (isConquestRpcMissingError(e)) {
            _cloudRpcUnavailable = true;
            debugPrint(
              'ConquestCampaignService: 025b RPC not live yet (Graceful Pending Queue active).',
            );
          } else {
            debugPrint('ConquestCampaignService stage sync deferred: $e');
          }
          remainingEvents.add(ev);
        }
      }

      final remainingChests = <PendingChestClaim>[];
      for (final ch in _progress.pendingChestClaims) {
        if (_cloudRpcUnavailable) {
          remainingChests.add(ch);
          continue;
        }
        try {
          await invoker('claim_conquest_chest', {
            'p_chapter_id': ch.chapterId,
            'p_stage_number': ch.stageNumber,
          });
        } catch (e) {
          if (isConquestRpcMissingError(e)) {
            _cloudRpcUnavailable = true;
            debugPrint(
              'ConquestCampaignService: claim_conquest_chest not live yet (queued).',
            );
          } else {
            debugPrint('ConquestCampaignService chest sync deferred: $e');
          }
          remainingChests.add(ch);
        }
      }

      _progress = _progress.copyWith(
        pendingStageEvents: remainingEvents,
        pendingChestClaims: remainingChests,
      );
      await _persistLocal();
      notifyListeners();
    } finally {
      _isFlushingQueue = false;
    }
  }

  /// Merges a cloud progress snapshot into local state using `GREATEST` + `Set Union`.
  Future<void> mergeCloudSnapshot(ConquestProgress cloudProgress) async {
    await init();
    _progress = _progress.mergeWith(cloudProgress);
    await _persistLocal();
    notifyListeners();
  }

  ConquestRpcInvoker? _resolveRpcInvoker() {
    if (rpcInvokerOverride != null) return rpcInvokerOverride;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return null;
      return (fn, params) => client
          .rpc(fn, params: params)
          .timeout(const Duration(seconds: 6));
    } catch (e) {
      debugPrint('ConquestCampaignService Supabase unavailable: $e');
      return null;
    }
  }
}
