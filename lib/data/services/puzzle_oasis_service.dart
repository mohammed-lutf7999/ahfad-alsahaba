import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/puzzle_oasis_models.dart';
import '../models/question_model.dart';
import 'cms_cache_service.dart';
import 'daily_challenge_service.dart';
import 'profile_service.dart';
import 'question/question_cms_merger.dart';
import 'question/question_pack_cache_service.dart';

/// Local-first, zero-data-loss & cloud-synced service for
/// «واحة الألغاز والمعرفة» (Plan 22 / M41 + Plan 24 / M48 Cloud Stages).
class PuzzleOasisService extends ChangeNotifier {
  PuzzleOasisService._internal() {
    CmsCacheService.instance.registerOnBundleApplied(() {
      if (_packLoaded) {
        _rebuildMergedStages(
          packData: QuestionPackCacheService.instance
              .getCachedPackInMemory(oasisCategoryId),
        );
        notifyListeners();
        unawaited(refreshCloudStages());
      }
    });
  }
  static final PuzzleOasisService instance = PuzzleOasisService._internal();

  static const String oasisCategoryId = 'puzzle_oasis';
  static const String _packAssetPath = 'assets/puzzles/oasis_core_pack.json';
  static const String _prefsKeyPrefix = 'oasis_progress_v1_';
  static const int masteryUpgradeBonusDinars = 15;
  static const int dailyBonusDinars = 25;

  List<OasisStage> _baseStages = const [];
  List<OasisStage> _stages = const [];
  OasisProfileState _state = const OasisProfileState();
  String? _loadedProfileKey;
  bool _packLoaded = false;

  @visibleForTesting
  DateTime Function() clock = () => DateTime.now().toUtc();

  List<OasisStage> get stages => _stages;
  OasisProfileState get state => _state;

  String _activeProfileKey() {
    final p = ProfileService.instance.activeProfile;
    return p?.id ?? 'default';
  }

  /// Today's UTC date formatted `YYYY-MM-DD`.
  String get todayUtcDateKey {
    final now = clock();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  /// Deterministic Daily Oasis Stage based on UTC day-of-year.
  OasisStage? get dailyStage {
    if (_stages.isEmpty) return null;
    final now = clock();
    final daySeed = now.year * 1000 + now.month * 31 + now.day;
    return _stages[daySeed % _stages.length];
  }

  Future<void> init({bool forceReload = false}) async {
    if (!_packLoaded || forceReload) {
      await _loadPack();
    } else {
      _rebuildMergedStages(
        packData: QuestionPackCacheService.instance
            .getCachedPackInMemory(oasisCategoryId),
      );
    }
    final key = _activeProfileKey();
    if (_loadedProfileKey != key || forceReload) {
      _loadedProfileKey = key;
      await _loadLocalState(key);
      notifyListeners();
    }
    unawaited(refreshCloudStages());
  }

  Future<void> _loadPack() async {
    try {
      final raw = await rootBundle.loadString(_packAssetPath);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = (map['stages'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => OasisStage.fromJson(Map<String, dynamic>.from(m)))
          .where((s) => s.id.isNotEmpty && s.questions.isNotEmpty)
          .toList()
        ..sort((a, b) => a.index.compareTo(b.index));
      _baseStages = List.unmodifiable(list);
      _packLoaded = true;
      _rebuildMergedStages(
        packData: QuestionPackCacheService.instance
            .getCachedPackInMemory(oasisCategoryId),
      );
    } catch (e) {
      debugPrint('PuzzleOasisService: failed loading pack: $e');
      _baseStages = const [];
      _stages = const [];
    }
  }

  /// Hydrates any published Gzip CDN `puzzle_oasis` pack and merges cloud
  /// CMS questions/overrides on top of bundled `oasis_core_pack.json` stages.
  Future<void> refreshCloudStages() async {
    if (!_packLoaded) {
      await _loadPack();
    }
    Map<String, dynamic>? packData = QuestionPackCacheService.instance
        .getCachedPackInMemory(oasisCategoryId);
    final oasisCat =
        CmsCacheService.instance.snapshot.quizCategories[oasisCategoryId];
    if (oasisCat != null &&
        oasisCat.packVersion > 0 &&
        oasisCat.packStoragePath.isNotEmpty) {
      packData =
          await QuestionPackCacheService.instance.ensurePackLoaded(oasisCat) ??
              packData;
    }
    _rebuildMergedStages(packData: packData);
    notifyListeners();
  }

  void _rebuildMergedStages({Map<String, dynamic>? packData}) {
    final cms = CmsCacheService.instance;
    final snapshot = cms.snapshot;
    final hiddenQIds = QuestionCmsMerger.collectHiddenQuestionIds(
      oasisCategoryId,
      snapshot: snapshot,
      packData: packData,
    );

    final cloudByStage = <int, List<Question>>{};

    // 1. Hydrate published Gzip pack levels (`levels["19"] = [...]`)
    final rawPackLevels = packData?['levels'];
    if (rawPackLevels is Map) {
      for (final entry in rawPackLevels.entries) {
        final lvl = int.tryParse(entry.key.toString().trim());
        if (lvl == null || lvl < 1 || lvl > 100) continue;
        final rawList = entry.value;
        if (rawList is! List) continue;
        final bucket = cloudByStage.putIfAbsent(lvl, () => <Question>[]);
        for (final item in rawList) {
          if (item is! Map) continue;
          final q = QuestionCmsMerger.mapQuestionEntry(
            Map<String, dynamic>.from(item),
            categoryId: oasisCategoryId,
            levelNumber: lvl,
          );
          if (q.id.isNotEmpty && !hiddenQIds.contains(q.id)) {
            bucket.add(q);
          }
        }
      }
    }

    // 2. Overlay live `CmsCacheSnapshot.quizQuestions` (`category_id == 'puzzle_oasis'`)
    final dynOasisQs = snapshot.quizQuestions.values
        .where((q) => q.categoryId == oasisCategoryId && q.isVisible)
        .toList()
      ..sort((a, b) {
        final cmp = a.sortOrder.compareTo(b.sortOrder);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    for (final dq in dynOasisQs) {
      if (hiddenQIds.contains(dq.id)) continue;
      final mapped = QuestionCmsMerger.mapDynamicQuestion(dq);
      final bucket =
          cloudByStage.putIfAbsent(dq.levelNumber, () => <Question>[]);
      final existingIdx = bucket.indexWhere((x) => x.id == mapped.id);
      if (existingIdx >= 0) {
        bucket[existingIdx] = mapped;
      } else {
        bucket.add(mapped);
      }
    }

    final baseByIndex = <int, OasisStage>{
      for (final s in _baseStages) s.index: s,
    };
    final allIndices = <int>{...baseByIndex.keys, ...cloudByStage.keys}.toList()
      ..sort();

    final merged = <OasisStage>[];
    for (final idx in allIndices) {
      if (cms.isLevelHidden(oasisCategoryId, idx)) continue;
      final base = baseByIndex[idx];
      final cloudList = cloudByStage[idx] ?? const <Question>[];

      if (base != null) {
        final combined = base.questions
            .where((q) => !hiddenQIds.contains(q.id))
            .toList();
        for (final cq in cloudList) {
          final matchIdx = combined.indexWhere((x) => x.id == cq.id);
          if (matchIdx >= 0) {
            combined[matchIdx] = cq;
          } else {
            combined.add(cq);
          }
        }
        if (combined.isEmpty) continue;
        merged.add(
          OasisStage(
            id: base.id,
            index: base.index,
            title: base.title,
            subtitle: base.subtitle,
            primaryMode: base.primaryMode,
            rewardDinars: base.rewardDinars,
            iconName: base.iconName,
            questions: List.unmodifiable(combined),
          ),
        );
      } else if (cloudList.isNotEmpty) {
        final mode = cloudList.first.questionType;
        merged.add(
          OasisStage(
            id: 'oasis_cloud_$idx',
            index: idx,
            title: 'واحة ${mode.arabicLabel} ($idx)',
            subtitle: 'مرحلة سحابية متجددة ☁️ • ${cloudList.length} ألغاز تفاعلية',
            primaryMode: mode,
            rewardDinars: 30,
            iconName: _iconForMode(mode),
            questions: List.unmodifiable(cloudList),
          ),
        );
      }
    }

    _stages = List.unmodifiable(merged.isNotEmpty ? merged : _baseStages);
  }

  static String _iconForMode(QuestionType mode) {
    switch (mode) {
      case QuestionType.wordWheel:
        return 'donut_large';
      case QuestionType.miniCrossword:
        return 'grid_on';
      case QuestionType.letterTiles:
        return 'apps';
      case QuestionType.sequenceOrder:
        return 'reorder';
      case QuestionType.matchPairs:
        return 'compare_arrows';
      case QuestionType.trueFalseSwipe:
        return 'swipe';
      case QuestionType.mcq:
        return 'extension';
    }
  }

  Future<void> _loadLocalState(String profileKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefsKeyPrefix$profileKey');
    if (raw == null || raw.isEmpty) {
      _state = const OasisProfileState();
      return;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _state = OasisProfileState.fromJson(map);
    } catch (_) {
      _state = const OasisProfileState();
    }
  }

  Future<void> _persistLocal() async {
    final key = _loadedProfileKey ?? _activeProfileKey();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_prefsKeyPrefix$key',
      jsonEncode(_state.toJson()),
    );
  }

  static int computeStars({
    required int correctCount,
    required int totalQuestions,
  }) {
    if (totalQuestions <= 0 || correctCount <= 0) return 0;
    final ratio = correctCount / totalQuestions;
    if (ratio >= 0.999) return 3;
    if (ratio >= 0.70) return 2;
    if (ratio >= 0.50) return 1;
    return 0;
  }

  /// Spends player coins for an in-puzzle hint, returning `true` on success.
  Future<bool> purchaseHint({int cost = 15}) async {
    final profile = ProfileService.instance.activeProfile;
    if (profile == null || profile.coins < cost) return false;
    profile.coins -= cost;
    await ProfileService.instance.saveActiveProfileAndSync();
    notifyListeners();
    return true;
  }

  /// Records a completed Oasis stage with anti-inflation rewards & cloud sync.
  Future<OasisStageOutcome> recordStageCompletion({
    required OasisStage stage,
    required int correctCount,
    required int totalQuestions,
    required int elapsedMs,
    int bonusWordsFoundInRun = 0,
    bool isDailyAttempt = false,
  }) async {
    await init();
    final starsEarned = computeStars(
      correctCount: correctCount,
      totalQuestions: totalQuestions,
    );
    final passed = starsEarned >= 1;
    final prevEntry = _state.stages[stage.id];
    final prevStars = prevEntry?.stars ?? 0;
    final isFirstClear = passed && prevStars == 0;

    var dinars = 0;
    if (isFirstClear) {
      dinars += stage.rewardDinars;
    } else if (passed && prevStars < 3 && starsEarned == 3) {
      dinars += masteryUpgradeBonusDinars;
    }

    var dailyBonusAwarded = false;
    var nextStreak = _state.dailyStreak;
    var nextDailyDate = _state.lastDailyDate;
    final todayKey = todayUtcDateKey;
    final matchesToday =
        isDailyAttempt || (dailyStage != null && dailyStage!.id == stage.id);
    if (passed && matchesToday && _state.lastDailyDate != todayKey) {
      dailyBonusAwarded = true;
      dinars += dailyBonusDinars;
      nextStreak = _computeNextStreak(_state.lastDailyDate, todayKey);
      nextDailyDate = todayKey;
    }

    final scoreAdded = passed
        ? (isFirstClear
            ? correctCount * 15
            : (starsEarned > prevStars ? (starsEarned - prevStars) * 15 : 0))
        : 0;

    if (passed) {
      final updatedMap = Map<String, OasisStageProgress>.from(_state.stages);
      final incoming = OasisStageProgress(
        stars: starsEarned,
        bestMs: elapsedMs > 0 ? elapsedMs : 0,
        completedAtIso: clock().toIso8601String(),
      );
      updatedMap[stage.id] =
          prevEntry == null ? incoming : prevEntry.mergeMonotonic(incoming);

      _state = _state.copyWith(
        stages: updatedMap,
        dailyStreak: nextStreak,
        lastDailyDate: nextDailyDate,
        totalSolved: _state.totalSolved + correctCount,
        bonusWordsFound: _state.bonusWordsFound + bonusWordsFoundInRun,
      );

      final profile = ProfileService.instance.activeProfile;
      if (profile != null) {
        if (dinars > 0) profile.coins += dinars;
        if (scoreAdded > 0) profile.addScore(scoreAdded);
        await ProfileService.instance.saveActiveProfileAndSync();
      }
      unawaited(
        DailyChallengeService.instance.recordGameplayProgress(
          correctAnswers: correctCount,
          battlesWon: 1,
        ),
      );

      await _persistLocal();
      notifyListeners();
      unawaited(syncToCloud());
    }

    return OasisStageOutcome(
      stageId: stage.id,
      starsEarned: starsEarned,
      correctCount: correctCount,
      totalQuestions: totalQuestions,
      dinarsAwarded: dinars,
      scoreAdded: scoreAdded,
      isFirstClear: isFirstClear,
      isDailyBonusAwarded: dailyBonusAwarded,
      newDailyStreak: nextStreak,
    );
  }

  int _computeNextStreak(String? lastDateKey, String todayKey) {
    if (lastDateKey == null || lastDateKey.isEmpty) return 1;
    final lastDt = DateTime.tryParse(lastDateKey);
    final todayDt = DateTime.tryParse(todayKey);
    if (lastDt == null || todayDt == null) return 1;
    final diffDays = todayDt.difference(lastDt).inDays;
    if (diffDays == 1) return _state.dailyStreak + 1;
    if (diffDays == 0) return _state.dailyStreak;
    return 1;
  }

  /// Syncs local Oasis progress monotonically to Supabase (`028a` RPC).
  Future<void> syncToCloud() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      final res = await client.rpc(
        'sync_puzzle_oasis_progress',
        params: {
          'p_highest_unlocked_stage': _state.completedStageCount + 1,
          'p_completed_stages':
              _state.stages.map((k, v) => MapEntry(k, v.toJson())),
          'p_total_puzzles_solved': _state.totalSolved,
          'p_daily_puzzle_streak': _state.dailyStreak,
          'p_last_daily_puzzle_date': _state.lastDailyDate,
          'p_total_stars': _state.totalStars,
        },
      );
      if (res is Map) {
        final remote = OasisProfileState.fromJson(
          Map<String, dynamic>.from(res),
        );
        _state = _state.mergeMonotonic(remote);
        await _persistLocal();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('PuzzleOasisService: cloud sync skipped ($e)');
    }
  }

  /// Pulls cloud Oasis progress and performs monotonic `GREATEST` merge.
  Future<void> pullAndMergeFromCloud() async {
    await init();
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      final res = await client.rpc('get_my_puzzle_oasis_progress');
      if (res is Map) {
        final remote = OasisProfileState.fromJson(
          Map<String, dynamic>.from(res),
        );
        _state = _state.mergeMonotonic(remote);
        await _persistLocal();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('PuzzleOasisService: cloud pull skipped ($e)');
    }
  }

  /// Deletes cloud Oasis progress for the authenticated user (account deletion).
  Future<bool> deleteCloudProgress() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return false;
      await client.rpc('delete_own_puzzle_oasis_progress');
      return true;
    } catch (e) {
      debugPrint('PuzzleOasisService: deleteCloudProgress skipped ($e)');
      return false;
    }
  }

  /// Clears local Oasis progress in RAM and `SharedPreferences`.
  Future<void> clearLocalState({bool allProfiles = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (allProfiles) {
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_prefsKeyPrefix))
          .toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } else {
      final key = _loadedProfileKey ?? _activeProfileKey();
      await prefs.remove('$_prefsKeyPrefix$key');
    }
    _state = const OasisProfileState();
    _loadedProfileKey = null;
    notifyListeners();
  }
}
