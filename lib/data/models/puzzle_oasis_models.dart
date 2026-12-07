import 'question_model.dart';

/// A curated playable stage inside «واحة الألغاز والكلمات الإسلامية».
class OasisStage {
  final String id;
  final int index;
  final String title;
  final String subtitle;
  final QuestionType primaryMode;
  final int rewardDinars;
  final String iconName;
  final List<Question> questions;

  const OasisStage({
    required this.id,
    required this.index,
    required this.title,
    required this.subtitle,
    required this.primaryMode,
    required this.rewardDinars,
    required this.iconName,
    required this.questions,
  });

  factory OasisStage.fromJson(Map<String, dynamic> json) {
    final rawQs = (json['questions'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Question.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return OasisStage(
      id: (json['id'] ?? '').toString().trim(),
      index: (json['index'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '').toString().trim(),
      subtitle: (json['subtitle'] ?? '').toString().trim(),
      primaryMode: QuestionType.fromWire(
        (json['primaryMode'] ?? json['primary_mode'])?.toString(),
      ),
      rewardDinars: (json['rewardDinars'] ?? json['reward_dinars'] as num?)
              ?.toInt() ??
          25,
      iconName: (json['icon'] ?? 'extension').toString().trim(),
      questions: rawQs,
    );
  }
}

/// Persisted progress for a single Oasis stage (`GREATEST` stars / `MIN` bestMs).
class OasisStageProgress {
  final int stars;
  final int bestMs;
  final String? completedAtIso;

  const OasisStageProgress({
    this.stars = 0,
    this.bestMs = 0,
    this.completedAtIso,
  });

  factory OasisStageProgress.fromJson(Map<String, dynamic> json) {
    return OasisStageProgress(
      stars: ((json['stars'] as num?)?.toInt() ?? 0).clamp(0, 3),
      bestMs: ((json['best_ms'] ?? json['bestMs']) as num?)?.toInt() ?? 0,
      completedAtIso: (json['completed_at'] ?? json['completedAt'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'stars': stars,
        'best_ms': bestMs,
        if (completedAtIso != null) 'completed_at': completedAtIso,
      };

  OasisStageProgress mergeMonotonic(OasisStageProgress other) {
    final mergedStars = stars >= other.stars ? stars : other.stars;
    final int mergedBestMs;
    if (bestMs <= 0) {
      mergedBestMs = other.bestMs;
    } else if (other.bestMs <= 0) {
      mergedBestMs = bestMs;
    } else {
      mergedBestMs = bestMs <= other.bestMs ? bestMs : other.bestMs;
    }
    return OasisStageProgress(
      stars: mergedStars,
      bestMs: mergedBestMs,
      completedAtIso: completedAtIso ?? other.completedAtIso,
    );
  }
}

/// Aggregated player progress in «واحة الألغاز والكلمات الإسلامية».
class OasisProfileState {
  final Map<String, OasisStageProgress> stages;
  final int dailyStreak;
  final String? lastDailyDate;
  final int totalSolved;
  final int bonusWordsFound;

  const OasisProfileState({
    this.stages = const {},
    this.dailyStreak = 0,
    this.lastDailyDate,
    this.totalSolved = 0,
    this.bonusWordsFound = 0,
  });

  int get totalStars =>
      stages.values.fold<int>(0, (sum, entry) => sum + entry.stars);

  int get completedStageCount =>
      stages.values.where((entry) => entry.stars >= 1).length;

  int starsForStage(String stageId) => stages[stageId]?.stars ?? 0;

  bool isDailyCompletedFor(String utcDateKey) => lastDailyDate == utcDateKey;

  OasisProfileState copyWith({
    Map<String, OasisStageProgress>? stages,
    int? dailyStreak,
    String? lastDailyDate,
    int? totalSolved,
    int? bonusWordsFound,
  }) {
    return OasisProfileState(
      stages: stages ?? this.stages,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      totalSolved: totalSolved ?? this.totalSolved,
      bonusWordsFound: bonusWordsFound ?? this.bonusWordsFound,
    );
  }

  factory OasisProfileState.fromJson(Map<String, dynamic> json) {
    final rawStages = json['completed_stages'] ?? json['stages'];
    final map = <String, OasisStageProgress>{};
    if (rawStages is Map) {
      rawStages.forEach((key, value) {
        if (value is Map) {
          map[key.toString()] = OasisStageProgress.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }
    return OasisProfileState(
      stages: map,
      dailyStreak: ((json['daily_puzzle_streak'] ??
                  json['daily_streak'] ??
                  json['dailyStreak']) as num?)
              ?.toInt() ??
          0,
      lastDailyDate: (json['last_daily_puzzle_date'] ??
              json['last_daily_date'] ??
              json['lastDailyDate'])
          ?.toString(),
      totalSolved: ((json['total_puzzles_solved'] ??
                  json['total_solved'] ??
                  json['totalSolved']) as num?)
              ?.toInt() ??
          0,
      bonusWordsFound:
          ((json['bonus_words_found'] ?? json['bonusWordsFound']) as num?)
                  ?.toInt() ??
              0,
    );
  }

  Map<String, dynamic> toJson() => {
        'stages': stages.map((k, v) => MapEntry(k, v.toJson())),
        'daily_streak': dailyStreak,
        if (lastDailyDate != null) 'last_daily_date': lastDailyDate,
        'total_solved': totalSolved,
        'bonus_words_found': bonusWordsFound,
      };

  /// Monotonic `GREATEST` merge so progress never regresses across devices.
  OasisProfileState mergeMonotonic(OasisProfileState remote) {
    final merged = Map<String, OasisStageProgress>.from(stages);
    remote.stages.forEach((stageId, remoteEntry) {
      final localEntry = merged[stageId];
      merged[stageId] = localEntry == null
          ? remoteEntry
          : localEntry.mergeMonotonic(remoteEntry);
    });
    String? bestDate = lastDailyDate;
    int nextStreak = dailyStreak;
    if (remote.lastDailyDate != null) {
      if (bestDate == null || remote.lastDailyDate!.compareTo(bestDate) > 0) {
        bestDate = remote.lastDailyDate;
        nextStreak = remote.dailyStreak;
      } else if (remote.lastDailyDate == bestDate) {
        nextStreak = dailyStreak >= remote.dailyStreak
            ? dailyStreak
            : remote.dailyStreak;
      }
    }
    return OasisProfileState(
      stages: merged,
      dailyStreak: nextStreak,
      lastDailyDate: bestDate,
      totalSolved: totalSolved >= remote.totalSolved
          ? totalSolved
          : remote.totalSolved,
      bonusWordsFound: bonusWordsFound >= remote.bonusWordsFound
          ? bonusWordsFound
          : remote.bonusWordsFound,
    );
  }
}

/// Result returned when a player finishes an Oasis stage.
class OasisStageOutcome {
  final String stageId;
  final int starsEarned;
  final int correctCount;
  final int totalQuestions;
  final int dinarsAwarded;
  final int scoreAdded;
  final bool isFirstClear;
  final bool isDailyBonusAwarded;
  final int newDailyStreak;

  const OasisStageOutcome({
    required this.stageId,
    required this.starsEarned,
    required this.correctCount,
    required this.totalQuestions,
    required this.dinarsAwarded,
    required this.scoreAdded,
    required this.isFirstClear,
    required this.isDailyBonusAwarded,
    required this.newDailyStreak,
  });
}
