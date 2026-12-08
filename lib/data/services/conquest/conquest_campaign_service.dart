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
import '../daily_challenge_service.dart';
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
  Future<void>? _inFlightFlush;

  @visibleForTesting
  ConquestRpcInvoker? rpcInvokerOverride;

  @visibleForTesting
  Future<void> Function({bool syncInventory})? profileSyncInvokerOverride;

  ConquestProgress get progress => _progress;
  bool get isInitialized => _initialized;
  bool get cloudRpcUnavailable => _cloudRpcUnavailable;
  int get pendingUnreconciledCoins => _progress.pendingUnreconciledCoins;

  /// Awaits any currently executing `025b` flush so external cloud syncs
  /// (e.g., `CloudSyncService.syncProfileToCloud`) never race with an
  /// in-flight conquest coin reconciliation.
  Future<void> waitForInFlightFlush() async {
    while (_inFlightFlush != null) {
      try {
        await _inFlightFlush!;
      } catch (e) {
        debugPrint('ConquestCampaignService waitForInFlightFlush notice: $e');
        break;
      }
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _progress = ConquestProgress.initial();
    _loadedProfileId = null;
    _initialized = false;
    _cloudRpcUnavailable = false;
    _inFlightFlush = null;
    rpcInvokerOverride = null;
    profileSyncInvokerOverride = null;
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

  /// Returns `true` for deterministic PostgreSQL business-rule rejections
  /// (`P0001` raised by `025b` validation guards) so a single invalid/stale
  /// event can NEVER permanently deadlock the FIFO sync queue.
  /// Authentication errors are treated as transient so session refresh retries.
  @visibleForTesting
  static bool isPermanentRejectionError(Object error) {
    if (error is PostgrestException && error.code == 'P0001') {
      final msg = error.message.toLowerCase();
      if (msg.contains('authentication required')) return false;
      return true;
    }
    return false;
  }

  /// Clears in-memory RAM state and removes persisted Conquest keys from
  /// `SharedPreferences` (used by reset progress, sign-out, profile deletion,
  /// and full account deletion).
  Future<void> clearLocalState({
    bool removeAllStoredKeys = false,
    String? profileId,
  }) async {
    await waitForInFlightFlush();
    final prefs = await SharedPreferences.getInstance();
    if (removeAllStoredKeys) {
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_prefsPrefix))
          .toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
      _progress = ConquestProgress.initial();
      _loadedProfileId = null;
      _initialized = false;
      _cloudRpcUnavailable = false;
      notifyListeners();
      return;
    }

    if (profileId != null && profileId.isNotEmpty) {
      await prefs.remove('$_prefsPrefix$profileId');
      if (_loadedProfileId == profileId) {
        _progress = ConquestProgress.initial();
        _loadedProfileId = null;
        _initialized = false;
        notifyListeners();
      }
    }
  }

  /// Deletes the authenticated player's cloud Conquest campaign progress via
  /// `025b` `delete_own_conquest_progress()` (Google Play Data Deletion Policy).
  Future<bool> deleteCloudProgress() async {
    final invoker = _resolveRpcInvoker();
    if (invoker == null) return false;
    try {
      await invoker('delete_own_conquest_progress', const {});
      return true;
    } catch (e) {
      if (isConquestRpcMissingError(e)) {
        _cloudRpcUnavailable = true;
        debugPrint(
          'ConquestCampaignService: delete_own_conquest_progress not live yet.',
        );
      } else {
        debugPrint('ConquestCampaignService cloud delete notice: $e');
      }
      return false;
    }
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

  /// Returns `true` if [chapterId] (`1..10`) is unlocked by player progression.
  bool isChapterUnlocked(int chapterId) {
    if (chapterId <= 1) return true;
    if (chapterId > ConquestChaptersCatalog.maxChapterId) return false;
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

  /// Canonical anti-inflation stage coin formula — 100% identical to
  /// `025b_conquest_campaign_rpcs.sql` (`record_conquest_stage_result`).
  static int computeStageCoins({
    required bool isBoss,
    required int prevStars,
    required int newStars,
  }) {
    if (newStars < 1) return 0;
    if (prevStars == 0) {
      if (isBoss) {
        return newStars == 3
            ? 150
            : newStars == 2
                ? 110
                : 80;
      }
      return newStars == 3
          ? 100
          : newStars == 2
              ? 75
              : 50;
    }
    if (prevStars < 3 && newStars == 3) {
      return 30;
    }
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
    final key = ConquestStage.canonicalStageKey(chapterId, stageNumber);
    final prevStars = _progress.starsForStage(chapterId, stageNumber);
    final prevBestScore = _progress.bestScoreForStage(chapterId, stageNumber);
    final prevHighestChapter = _progress.highestChapterUnlocked;

    final coinsAwarded = computeStageCoins(
      isBoss: isBoss,
      prevStars: prevStars,
      newStars: starsEarned,
    );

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
      chStarsAfter +=
          updatedStars[ConquestStage.canonicalStageKey(chapterId, s)] ?? 0;
    }
    if (chStarsAfter >= 30 && updatedFrames.add(chapter.chapterFrameId)) {
      newlyUnlockedFrame = chapter.chapterFrameName;
    }

    // Check if next chapter just unlocked (Boss 10 + >= 18 stars)
    var newHighest = prevHighestChapter;
    int? newlyUnlockedChapter;
    if (chapterId < ConquestChaptersCatalog.maxChapterId &&
        (updatedStars[ConquestStage.canonicalStageKey(chapterId, 10)] ?? 0) >=
            1 &&
        chStarsAfter >= ConquestProgress.minStarsToUnlockNextChapter &&
        chapterId + 1 > newHighest) {
      newHighest = chapterId + 1;
      newlyUnlockedChapter = newHighest;
    }

    final hasProgressionDelta = bestStars > prevStars ||
        bestScore > prevBestScore ||
        coinsAwarded > 0 ||
        newlyUnlockedTitle != null ||
        newlyUnlockedScroll != null ||
        newlyUnlockedFrame != null;

    final eventId =
        'ev_${chapterId}_${stageNumber}_${DateTime.now().microsecondsSinceEpoch}';
    final updatedPending = List<PendingStageEvent>.from(
      _progress.pendingStageEvents,
    );
    if (passed && hasProgressionDelta) {
      updatedPending.add(
        PendingStageEvent(
          eventId: eventId,
          chapterId: chapterId,
          stageNumber: stageNumber,
          stars: starsEarned,
          score: score,
          coinsPending: coinsAwarded,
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

    // Apply real economy & profile updates locally immediately (0ms).
    // Note: generic `CloudSyncService` subtracts `pendingUnreconciledCoins`
    // from `user_progress.coins` so `025b` NEVER double-credits on live sync.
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
      await ProfileService.instance.saveActiveProfile();
      unawaited(
        DailyChallengeService.instance.recordGameplayProgress(
          correctAnswers: correctCount,
          battlesWon: 1,
        ),
      );
    }

    await _persistLocal();
    notifyListeners();

    if (passed) {
      final hasProfileDelta = profile != null &&
          (scoreAdded > 0 ||
              coinsAwarded > 0 ||
              newlyUnlockedTitle != null ||
              newlyUnlockedFrame != null);
      unawaited(
        _flushThenSyncProfile(
          shouldSyncProfile: hasProfileDelta,
          syncInventory:
              newlyUnlockedTitle != null || newlyUnlockedFrame != null,
        ),
      );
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
    final chestKey = stage.chestKey;
    if (_progress.isChestClaimed(chapterId, stageNumber)) {
      return const ConquestChestOutcome(
        success: false,
        alreadyClaimed: true,
        message: 'تم استلام هذا الصندوق مسبقاً',
      );
    }

    final updatedChests = Set<String>.from(_progress.claimedChests)
      ..add(chestKey);
    final updatedPendingChests = List<PendingChestClaim>.from(
      _progress.pendingChestClaims,
    )..add(
        PendingChestClaim(
          chapterId: chapterId,
          stageNumber: stageNumber,
          coinsPending: stage.chestCoins,
        ),
      );

    _progress = _progress.copyWith(
      claimedChests: updatedChests,
      pendingChestClaims: updatedPendingChests,
    );

    final profile = ProfileService.instance.activeProfile;
    if (profile != null) {
      profile.coins += stage.chestCoins;
      await ProfileService.instance.saveActiveProfile();
    }

    await _persistLocal();
    notifyListeners();
    unawaited(
      _flushThenSyncProfile(
        shouldSyncProfile: profile != null,
        syncInventory: false,
      ),
    );

    return ConquestChestOutcome(
      success: true,
      coinsAwarded: stage.chestCoins,
      message: 'تم فتح صندوق الفتح! +${stage.chestCoins} عملة ذهبية',
    );
  }

  /// Deterministic sequential sync pipeline: flushes `025b` conquest RPCs FIRST
  /// so authoritative coins are reconciled before `CloudSyncService` writes
  /// `user_progress` / `leaderboard` / `user_inventory`.
  Future<void> _flushThenSyncProfile({
    required bool shouldSyncProfile,
    required bool syncInventory,
  }) async {
    await flushPendingSync();
    if (!shouldSyncProfile) return;
    final syncInvoker = profileSyncInvokerOverride;
    if (syncInvoker != null) {
      await syncInvoker(syncInventory: syncInventory);
    } else {
      await ProfileService.instance.syncActiveProfileInBackground(
        syncInventory: syncInventory,
      );
    }
  }

  /// Flushes any queued stage completions or chest claims to Supabase (`025b`).
  ///
  /// When `025b` succeeds, adopts the authoritative server `new_coins` balance
  /// (plus any still-pending local items) so coins are NEVER double-credited.
  /// When `025b` is not yet deployed (`PGRST202` / `42883`), retains the queue
  /// silently for Gate 4. Halts immediately on any transient network error to
  /// preserve strict sequential stage ordering on the server.
  Future<void> flushPendingSync() async {
    if (_inFlightFlush != null) {
      return _inFlightFlush!;
    }
    if (_cloudRpcUnavailable || !_progress.hasPendingSync) {
      return;
    }

    final invoker = _resolveRpcInvoker();
    if (invoker == null) return;

    final future = _executeFlush(invoker);
    _inFlightFlush = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightFlush, future)) {
        _inFlightFlush = null;
      }
    }
  }

  Future<void> _executeFlush(ConquestRpcInvoker invoker) async {
    int? authoritativeServerCoins;
    var reconciliationDelta = 0;
    var needsCloudResync = false;
    final snapshotEvents = List<PendingStageEvent>.from(
      _progress.pendingStageEvents,
    );
    final snapshotChests = List<PendingChestClaim>.from(
      _progress.pendingChestClaims,
    );
    final settledEventIds = <String>{};
    final settledChestKeys = <String>{};

    var haltedOnError = false;
    for (final ev in snapshotEvents) {
      if (_cloudRpcUnavailable || haltedOnError) {
        break;
      }
      try {
        final res = await invoker('record_conquest_stage_result', {
          'p_chapter_id': ev.chapterId,
          'p_stage_number': ev.stageNumber,
          'p_stars': ev.stars,
          'p_score': ev.score,
          'p_client_event_id': ev.eventId,
        });
        settledEventIds.add(ev.eventId);
        if (res is Map) {
          final serverAwarded = (res['coins_awarded'] as num?)?.toInt() ?? 0;
          reconciliationDelta += (serverAwarded - ev.coinsPending);
          if (res['new_coins'] is num) {
            authoritativeServerCoins = (res['new_coins'] as num).toInt();
          }
        }
      } catch (e) {
        if (isConquestRpcMissingError(e)) {
          _cloudRpcUnavailable = true;
          debugPrint(
            'ConquestCampaignService: 025b RPC not live yet (Graceful Pending Queue active).',
          );
          haltedOnError = true;
          break;
        } else if (isPermanentRejectionError(e)) {
          debugPrint(
            'ConquestCampaignService dropping permanently rejected stage event ${ev.eventId}: $e',
          );
          settledEventIds.add(ev.eventId);
          reconciliationDelta -= ev.coinsPending;
          needsCloudResync = true;
        } else {
          debugPrint('ConquestCampaignService stage sync halted on error: $e');
          haltedOnError = true;
          break;
        }
      }
    }

    for (final ch in snapshotChests) {
      if (_cloudRpcUnavailable || haltedOnError) {
        break;
      }
      try {
        final res = await invoker('claim_conquest_chest', {
          'p_chapter_id': ch.chapterId,
          'p_stage_number': ch.stageNumber,
        });
        settledChestKeys.add(ch.key);
        if (res is Map) {
          final serverAwarded = (res['coins_awarded'] as num?)?.toInt() ?? 0;
          reconciliationDelta += (serverAwarded - ch.coinsPending);
          if (res['new_coins'] is num) {
            authoritativeServerCoins = (res['new_coins'] as num).toInt();
          }
        }
      } catch (e) {
        if (isConquestRpcMissingError(e)) {
          _cloudRpcUnavailable = true;
          debugPrint(
            'ConquestCampaignService: claim_conquest_chest not live yet (queued).',
          );
          haltedOnError = true;
          break;
        } else if (isPermanentRejectionError(e)) {
          debugPrint(
            'ConquestCampaignService dropping permanently rejected chest claim ${ch.key}: $e',
          );
          settledChestKeys.add(ch.key);
          reconciliationDelta -= ch.coinsPending;
          needsCloudResync = true;
        } else {
          debugPrint('ConquestCampaignService chest sync halted on error: $e');
          haltedOnError = true;
          break;
        }
      }
    }

    final remainingEvents = _progress.pendingStageEvents
        .where((ev) => !settledEventIds.contains(ev.eventId))
        .toList();
    final remainingChests = _progress.pendingChestClaims
        .where((ch) => !settledChestKeys.contains(ch.key))
        .toList();

    _progress = _progress.copyWith(
      pendingStageEvents: remainingEvents,
      pendingChestClaims: remainingChests,
    );

    // Reconcile local profile coins by exact per-event delta while honoring
    // the authoritative server floor — NEVER wipes unsynced offline classic coins
    // AND NEVER double-credits Conquest rewards!
    final profile = ProfileService.instance.activeProfile;
    final hasSettledWork =
        settledEventIds.isNotEmpty || settledChestKeys.isNotEmpty;
    if (profile != null && (hasSettledWork || authoritativeServerCoins != null)) {
      final adjustedLocal =
          (profile.coins + reconciliationDelta).clamp(0, 1 << 30);
      final serverFloor = authoritativeServerCoins != null
          ? authoritativeServerCoins + _progress.pendingUnreconciledCoins
          : adjustedLocal;
      final reconciled =
          adjustedLocal > serverFloor ? adjustedLocal : serverFloor;
      if (profile.coins != reconciled) {
        profile.coins = reconciled;
        await ProfileService.instance.saveActiveProfile();
      }
    }

    await _persistLocal();
    notifyListeners();

    if (needsCloudResync && !_cloudRpcUnavailable) {
      unawaited(syncFromCloud());
    }
  }

  /// Fetches authenticated player's cloud conquest progress (`get_conquest_progress`)
  /// and merges it losslessly via `GREATEST` + `Set Union` (without re-crediting coins).
  Future<bool> syncFromCloud() async {
    await init();
    if (_cloudRpcUnavailable) return false;
    final invoker = _resolveRpcInvoker();
    if (invoker == null) return false;

    try {
      final raw = await invoker('get_conquest_progress', const {});
      if (raw is Map) {
        final cloud = ConquestProgress.fromJson(Map<String, dynamic>.from(raw));
        await mergeCloudSnapshot(cloud);
        return true;
      }
      return false;
    } catch (e) {
      if (isConquestRpcMissingError(e)) {
        _cloudRpcUnavailable = true;
        debugPrint(
          'ConquestCampaignService: get_conquest_progress not live yet (local-first active).',
        );
      } else {
        debugPrint('ConquestCampaignService cloud pull deferred: $e');
      }
      return false;
    }
  }

  /// Merges a cloud progress snapshot into local state using `GREATEST` + `Set Union`
  /// and mirrors unlocked conquest titles/frames into `PlayerProfile.unlockedItemIds`.
  Future<void> mergeCloudSnapshot(ConquestProgress cloudProgress) async {
    await init();
    _progress = _progress.mergeWith(cloudProgress);

    final profile = ProfileService.instance.activeProfile;
    if (profile != null) {
      final mergedItems = <String>{
        ...profile.unlockedItemIds,
        ..._progress.unlockedTitles,
        ..._progress.unlockedFrames,
      };
      if (mergedItems.length != profile.unlockedItemIds.length) {
        profile.unlockedItemIds = mergedItems.toList();
        await ProfileService.instance.saveActiveProfile();
      }
    }

    await _persistLocal();
    notifyListeners();
  }

  /// Zero-Data-Loss migration called when a guest signs into Google (and their
  /// `activeProfile.id` changes from a local timestamp ID to the cloud profile ID)
  /// or when an authenticated session boots on a new device.
  ///
  /// Losslessly merges any local Conquest progress from [previousProfileId] and
  /// `guest` into [targetProfileId] via `GREATEST` + `Set Union`, mirrors unlocked
  /// titles/frames into `activeProfile.unlockedItemIds`, and triggers background
  /// cloud pull + pending queue flush.
  Future<void> migrateAndSyncForProfile({
    String? previousProfileId,
    required String targetProfileId,
    bool syncWithCloud = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    ConquestProgress readKey(String id) {
      final raw = prefs.getString('$_prefsPrefix$id');
      if (raw == null || raw.isEmpty) return ConquestProgress.initial();
      try {
        return ConquestProgress.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (e) {
        debugPrint('ConquestCampaignService migration decode ($id): $e');
        return ConquestProgress.initial();
      }
    }

    var merged = readKey(targetProfileId);
    if (previousProfileId != null &&
        previousProfileId.isNotEmpty &&
        previousProfileId != targetProfileId) {
      merged = merged.mergeWith(readKey(previousProfileId));
    }
    if (targetProfileId != 'guest') {
      merged = merged.mergeWith(readKey('guest'));
    }

    _progress = merged;
    _loadedProfileId = targetProfileId;
    _initialized = true;
    await prefs.setString(
      '$_prefsPrefix$targetProfileId',
      jsonEncode(_progress.toJson()),
    );

    // Clean up merged source keys so signing out and logging into a different
    // account on the same device can NEVER inherit stale guest/previous progress.
    if (previousProfileId != null &&
        previousProfileId.isNotEmpty &&
        previousProfileId != targetProfileId) {
      await prefs.remove('$_prefsPrefix$previousProfileId');
    }
    if (targetProfileId != 'guest') {
      await prefs.remove('${_prefsPrefix}guest');
    }

    final profile = ProfileService.instance.activeProfile;
    if (profile != null && profile.id == targetProfileId) {
      final mergedItems = <String>{
        ...profile.unlockedItemIds,
        ..._progress.unlockedTitles,
        ..._progress.unlockedFrames,
      };
      if (mergedItems.length != profile.unlockedItemIds.length) {
        profile.unlockedItemIds = mergedItems.toList();
        await ProfileService.instance.saveActiveProfile();
      }
    }

    notifyListeners();

    if (syncWithCloud) {
      unawaited(syncFromCloud().then((_) => flushPendingSync()));
    }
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
