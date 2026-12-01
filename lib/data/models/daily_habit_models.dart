/// Types of rotating weekly quests (reset every Friday automatically).
enum WeeklyQuestType {
  dailyChallenges,
  correctAnswers,
  libraryReads,
  battlesWon;

  String get wireKey => name;
}

/// A single Weekly Quest card tracked locally with coin rewards.
class WeeklyQuestItem {
  final WeeklyQuestType type;
  final String title;
  final String subtitle;
  final int target;
  final int progress;
  final int rewardCoins;
  final bool claimed;

  const WeeklyQuestItem({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.target,
    required this.progress,
    required this.rewardCoins,
    required this.claimed,
  });

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !claimed;
  double get ratio => target > 0 ? (progress / target).clamp(0.0, 1.0) : 0.0;

  WeeklyQuestItem copyWith({int? progress, bool? claimed}) {
    return WeeklyQuestItem(
      type: type,
      title: title,
      subtitle: subtitle,
      target: target,
      progress: progress ?? this.progress,
      rewardCoins: rewardCoins,
      claimed: claimed ?? this.claimed,
    );
  }
}

/// Completed record for a specific `YYYY-MM-DD` Unified Daily Challenge.
class DailyChallengeRecord {
  final String dateKey;
  final int correctCount;
  final int totalQuestions;
  final int score;
  final int stars;
  final int coinsAwarded;

  const DailyChallengeRecord({
    required this.dateKey,
    required this.correctCount,
    required this.totalQuestions,
    required this.score,
    required this.stars,
    required this.coinsAwarded,
  });

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'correctCount': correctCount,
        'totalQuestions': totalQuestions,
        'score': score,
        'stars': stars,
        'coinsAwarded': coinsAwarded,
      };

  factory DailyChallengeRecord.fromJson(Map<String, dynamic> json) {
    return DailyChallengeRecord(
      dateKey: (json['dateKey'] ?? '').toString(),
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 10,
      score: (json['score'] as num?)?.toInt() ?? 0,
      stars: (json['stars'] as num?)?.toInt() ?? 0,
      coinsAwarded: (json['coinsAwarded'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Combined state for the Unified Daily Challenge & Weekly Quests hub.
class DailyHabitState {
  static const int grandWeeklyChestCoins = 150;

  final String todayDateKey;
  final String activeWeekKey;
  final int dailyStreak;
  final String? lastCompletedDateKey;
  final DailyChallengeRecord? todayRecord;
  final List<WeeklyQuestItem> weeklyQuests;
  final bool grandChestClaimed;

  const DailyHabitState({
    required this.todayDateKey,
    required this.activeWeekKey,
    required this.dailyStreak,
    required this.lastCompletedDateKey,
    required this.todayRecord,
    required this.weeklyQuests,
    required this.grandChestClaimed,
  });

  bool get isTodayCompleted => todayRecord != null;

  int get completedWeeklyCount =>
      weeklyQuests.where((q) => q.isCompleted).length;

  bool get canClaimGrandChest =>
      !grandChestClaimed &&
      weeklyQuests.isNotEmpty &&
      weeklyQuests.every((q) => q.isCompleted);

  int get unclaimedRewardsCount {
    var count = weeklyQuests.where((q) => q.canClaim).length;
    if (canClaimGrandChest) count++;
    return count;
  }
}
