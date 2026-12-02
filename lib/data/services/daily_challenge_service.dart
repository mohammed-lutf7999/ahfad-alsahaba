import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../local/shared_prefs_service.dart';
import '../models/daily_habit_models.dart';
import '../models/question_model.dart';
import 'profile_service.dart';
import 'question_service.dart';

/// Deterministic Unified Daily Challenge (`10` date-seeded questions identical
/// for every player worldwide on a given day) + Friday-resetting Weekly Quests
/// & Grand Weekly Chest (`0` extra Supabase DDL; credits active profile & syncs).
class DailyChallengeService extends ChangeNotifier {
  DailyChallengeService._internal();
  static final DailyChallengeService instance =
      DailyChallengeService._internal();

  static const int dailyQuestionCount = 10;
  static const List<String> _dailyCategories = [
    'quran',
    'seerah',
    'hadith',
    'history',
    'fiqh',
    'aqeedah',
  ];

  static String dateKeyFor(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Anchors weekly quests cleanly to Friday (start of the Islamic week cycle).
  static String weekKeyFor(DateTime dt) {
    final normalized = DateTime(dt.year, dt.month, dt.day);
    final daysSinceFriday = (normalized.weekday - DateTime.friday + 7) % 7;
    final fridayStart = normalized.subtract(Duration(days: daysSinceFriday));
    return 'wk_${dateKeyFor(fridayStart)}';
  }

  /// Stable 32-bit FNV-1a hash so every device computes the exact same daily seed.
  static int deterministicSeedForDateKey(String dateKey) {
    var hash = 0x811c9dc5;
    for (final unit in dateKey.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1337 : hash;
  }

  static List<WeeklyQuestItem> _defaultQuests() => const [
        WeeklyQuestItem(
          type: WeeklyQuestType.dailyChallenges,
          title: 'فرسان المداومة',
          subtitle: 'أتمّ تحدي اليوم مرتين هذا الأسبوع',
          target: 2,
          progress: 0,
          rewardCoins: 60,
          claimed: false,
        ),
        WeeklyQuestItem(
          type: WeeklyQuestType.correctAnswers,
          title: 'حصاد المعرفة',
          subtitle: 'أجب عن 25 سؤالاً صحيحاً في أي طور',
          target: 25,
          progress: 0,
          rewardCoins: 75,
          claimed: false,
        ),
        WeeklyQuestItem(
          type: WeeklyQuestType.libraryReads,
          title: 'ورد القراءة والأذكار',
          subtitle: 'اقرأ 3 أذكار أو قصص من مكتبة الأحفاد',
          target: 3,
          progress: 0,
          rewardCoins: 50,
          claimed: false,
        ),
        WeeklyQuestItem(
          type: WeeklyQuestType.battlesWon,
          title: 'انتصار الميدان',
          subtitle: 'افتح مرحلة فتوحات أو فُز بنزال مباشر',
          target: 1,
          progress: 0,
          rewardCoins: 80,
          claimed: false,
        ),
      ];

  Map<String, dynamic> _readRawMap() {
    final raw = SharedPrefsService.getDailyHabitStateJson();
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (e) {
      debugPrint('DailyChallengeService parse notice: $e');
    }
    return <String, dynamic>{};
  }

  Future<void> _writeRawMap(Map<String, dynamic> map) async {
    await SharedPrefsService.saveDailyHabitStateJson(jsonEncode(map));
    notifyListeners();
  }

  DailyHabitState getState({DateTime? now}) {
    final current = now ?? DateTime.now();
    final todayKey = dateKeyFor(current);
    final weekKey = weekKeyFor(current);
    final raw = _readRawMap();

    final storedWeek = (raw['weekKey'] ?? '').toString();
    final isSameWeek = storedWeek == weekKey;
    final rawProgress = isSameWeek && raw['questProgress'] is Map
        ? Map<String, dynamic>.from(raw['questProgress'] as Map)
        : <String, dynamic>{};
    final rawClaimed = isSameWeek && raw['questClaimed'] is Map
        ? Map<String, dynamic>.from(raw['questClaimed'] as Map)
        : <String, dynamic>{};

    final quests = _defaultQuests().map((q) {
      final prog = (rawProgress[q.type.wireKey] as num?)?.toInt() ?? 0;
      final claimed = rawClaimed[q.type.wireKey] == true;
      return q.copyWith(
        progress: prog.clamp(0, q.target),
        claimed: claimed,
      );
    }).toList();

    DailyChallengeRecord? todayRec;
    if (raw['todayRecord'] is Map) {
      final parsed = DailyChallengeRecord.fromJson(
        Map<String, dynamic>.from(raw['todayRecord'] as Map),
      );
      if (parsed.dateKey == todayKey) {
        todayRec = parsed;
      }
    }

    final lastDate = raw['lastCompletedDateKey']?.toString();
    var streak = (raw['dailyStreak'] as num?)?.toInt() ?? 0;
    if (lastDate != null && lastDate.isNotEmpty) {
      final yesterdayKey = dateKeyFor(current.subtract(const Duration(days: 1)));
      if (lastDate != todayKey && lastDate != yesterdayKey) {
        streak = 0;
      }
    }

    return DailyHabitState(
      todayDateKey: todayKey,
      activeWeekKey: weekKey,
      dailyStreak: streak,
      lastCompletedDateKey: lastDate,
      todayRecord: todayRec,
      weeklyQuests: quests,
      grandChestClaimed: isSameWeek && raw['grandChestClaimed'] == true,
    );
  }

  /// Loads today's 10 deterministic questions shared by every player worldwide.
  Future<List<Question>> loadTodayQuestions({DateTime? now}) async {
    final todayKey = dateKeyFor(now ?? DateTime.now());
    final seed = deterministicSeedForDateKey(todayKey);
    final rng = Random(seed);
    final qs = QuestionService();
    final result = <Question>[];
    final seenIds = <String>{};

    for (var slot = 0; slot < dailyQuestionCount * 3 && result.length < dailyQuestionCount; slot++) {
      final cat = _dailyCategories[(seed + slot) % _dailyCategories.length];
      final level = 1 + rng.nextInt(10);
      final qIdx = rng.nextInt(10);
      final q = await qs.loadQuestionBySpec(
        categoryId: cat,
        levelNumber: level,
        questionIndex: qIdx,
        seed: seed,
        slotOffset: slot,
      );
      if (q != null && seenIds.add(q.id)) {
        result.add(q);
      }
    }
    return result;
  }

  /// Records completion of today's Unified Daily Challenge.
  /// Requires `stars >= 1` (`correctCount >= 5`) to complete the day, increment
  /// streak, advance Quest 1, and award bonus coins (prevents 0-star farming and
  /// lets players retry cleanly). Uses 0ms local save + background cloud sync.
  Future<DailyChallengeRecord> completeTodayChallenge({
    required int correctCount,
    required int totalQuestions,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final state = getState(now: current);
    final todayKey = state.todayDateKey;
    final weekKey = state.activeWeekKey;
    final alreadyDone = state.isTodayCompleted;

    final stars = correctCount >= 9
        ? 3
        : (correctCount >= 7 ? 2 : (correctCount >= 5 ? 1 : 0));
    final passed = stars >= 1;
    final scoreEarned = passed ? (correctCount * 40 + stars * 35) : 0;
    final coinsAwarded = (passed && !alreadyDone) ? (60 + stars * 20) : 0;

    final record = DailyChallengeRecord(
      dateKey: todayKey,
      correctCount: correctCount,
      totalQuestions: totalQuestions,
      score: scoreEarned,
      stars: stars,
      coinsAwarded: coinsAwarded,
    );

    final raw = _ensureWeekMap(_readRawMap(), weekKey);
    if (!passed) {
      if (correctCount > 0) {
        _incrementQuestInMap(raw, WeeklyQuestType.correctAnswers, correctCount);
        await _writeRawMap(raw);
      }
      return record;
    }

    if (!alreadyDone) {
      final yesterdayKey = dateKeyFor(current.subtract(const Duration(days: 1)));
      final nextStreak =
          state.lastCompletedDateKey == yesterdayKey ? state.dailyStreak + 1 : 1;
      final prevBest = (raw['bestDailyStreak'] as num?)?.toInt() ?? 0;
      final prevTotalDays = (raw['totalCompletedDays'] as num?)?.toInt() ?? 0;
      raw['dailyStreak'] = nextStreak;
      raw['bestDailyStreak'] = nextStreak > prevBest ? nextStreak : prevBest;
      raw['totalCompletedDays'] = prevTotalDays + 1;
      raw['lastCompletedDateKey'] = todayKey;
      raw['todayRecord'] = record.toJson();

      _incrementQuestInMap(raw, WeeklyQuestType.dailyChallenges, 1);
      if (correctCount > 0) {
        _incrementQuestInMap(raw, WeeklyQuestType.correctAnswers, correctCount);
      }
      await _writeRawMap(raw);
      unawaited(_syncHabitSummaryToCloud(raw));

      final profile = ProfileService.instance.activeProfile;
      if (profile != null) {
        profile.addScore(scoreEarned);
        profile.coins += coinsAwarded;
        await ProfileService.instance.saveActiveProfileLocally();
      }
    } else if (scoreEarned > (state.todayRecord?.score ?? 0)) {
      raw['todayRecord'] = DailyChallengeRecord(
        dateKey: todayKey,
        correctCount: correctCount,
        totalQuestions: totalQuestions,
        score: scoreEarned,
        stars: stars,
        coinsAwarded: state.todayRecord?.coinsAwarded ?? 0,
      ).toJson();
      await _writeRawMap(raw);
    }

    return record;
  }

  /// Clears all persisted Daily Challenge & Weekly Quests state on reset,
  /// sign-out, or account deletion so progress never leaks between accounts.
  Future<void> clearLocalState() async {
    await SharedPrefsService.saveDailyHabitStateJson('');
    notifyListeners();
  }

  /// Tracks gameplay actions across Solo Quiz, Conquest, Online, and Library.
  Future<void> recordGameplayProgress({
    int correctAnswers = 0,
    int libraryReads = 0,
    int battlesWon = 0,
    DateTime? now,
  }) async {
    if (correctAnswers <= 0 && libraryReads <= 0 && battlesWon <= 0) return;
    final weekKey = weekKeyFor(now ?? DateTime.now());
    final raw = _ensureWeekMap(_readRawMap(), weekKey);
    if (correctAnswers > 0) {
      _incrementQuestInMap(raw, WeeklyQuestType.correctAnswers, correctAnswers);
    }
    if (libraryReads > 0) {
      _incrementQuestInMap(raw, WeeklyQuestType.libraryReads, libraryReads);
    }
    if (battlesWon > 0) {
      _incrementQuestInMap(raw, WeeklyQuestType.battlesWon, battlesWon);
    }
    await _writeRawMap(raw);
  }

  Future<int> claimQuestReward(WeeklyQuestType type, {DateTime? now}) async {
    final current = now ?? DateTime.now();
    final state = getState(now: current);
    final target = state.weeklyQuests.firstWhere((q) => q.type == type);
    if (!target.canClaim) return 0;

    final raw = _ensureWeekMap(_readRawMap(), state.activeWeekKey);
    final claimed = Map<String, dynamic>.from(raw['questClaimed'] as Map);
    claimed[type.wireKey] = true;
    raw['questClaimed'] = claimed;
    await _writeRawMap(raw);

    await _creditCoins(target.rewardCoins);
    return target.rewardCoins;
  }

  Future<int> claimGrandWeeklyChest({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final state = getState(now: current);
    if (!state.canClaimGrandChest) return 0;

    final raw = _ensureWeekMap(_readRawMap(), state.activeWeekKey);
    raw['grandChestClaimed'] = true;
    raw['weeklyChestsClaimed'] =
        ((raw['weeklyChestsClaimed'] as num?)?.toInt() ?? 0) + 1;
    await _writeRawMap(raw);
    unawaited(_syncHabitSummaryToCloud(raw));

    await _creditCoins(DailyHabitState.grandWeeklyChestCoins);
    return DailyHabitState.grandWeeklyChestCoins;
  }

  /// Syncs a compact 5-key daily habit summary (`<= 140 bytes`) to Supabase
  /// `user_progress.daily_habit_summary` so Admin Dossier displays live streaks.
  Future<void> _syncHabitSummaryToCloud(Map<String, dynamic> raw) async {
    SupabaseClient? client;
    try {
      client = Supabase.instance.client;
    } catch (_) {
      return;
    }
    if (client.auth.currentUser == null) return;
    final streak = (raw['dailyStreak'] as num?)?.toInt() ?? 0;
    final best = (raw['bestDailyStreak'] as num?)?.toInt() ?? streak;
    final totalDays = (raw['totalCompletedDays'] as num?)?.toInt() ??
        (streak > 0 ? streak : 0);
    final chests = (raw['weeklyChestsClaimed'] as num?)?.toInt() ?? 0;
    final lastDate = (raw['lastCompletedDateKey'] ?? '').toString();
    try {
      await client.rpc(
        'sync_daily_habit_summary',
        params: {
          'p_summary': {
            'streak': streak,
            'best_streak': best < streak ? streak : best,
            'total_days': totalDays,
            'weekly_chests': chests,
            'last_date': lastDate,
          },
        },
      ).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('DailyChallengeService cloud summary sync deferred: $e');
    }
  }

  Future<void> _creditCoins(int coins) async {
    if (coins <= 0) return;
    final profile = ProfileService.instance.activeProfile;
    if (profile == null) return;
    profile.coins += coins;
    await ProfileService.instance.saveActiveProfileLocally();
  }

  Map<String, dynamic> _ensureWeekMap(
    Map<String, dynamic> raw,
    String weekKey,
  ) {
    if ((raw['weekKey'] ?? '').toString() != weekKey) {
      raw['weekKey'] = weekKey;
      raw['questProgress'] = <String, dynamic>{};
      raw['questClaimed'] = <String, dynamic>{};
      raw['grandChestClaimed'] = false;
    } else {
      raw['questProgress'] = raw['questProgress'] is Map
          ? Map<String, dynamic>.from(raw['questProgress'] as Map)
          : <String, dynamic>{};
      raw['questClaimed'] = raw['questClaimed'] is Map
          ? Map<String, dynamic>.from(raw['questClaimed'] as Map)
          : <String, dynamic>{};
    }
    return raw;
  }

  void _incrementQuestInMap(
    Map<String, dynamic> raw,
    WeeklyQuestType type,
    int delta,
  ) {
    final progress = Map<String, dynamic>.from(raw['questProgress'] as Map);
    final def = _defaultQuests().firstWhere((q) => q.type == type);
    final cur = (progress[type.wireKey] as num?)?.toInt() ?? 0;
    progress[type.wireKey] = (cur + delta).clamp(0, def.target);
    raw['questProgress'] = progress;
  }
}
