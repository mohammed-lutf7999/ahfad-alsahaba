import 'package:flutter/material.dart';

/// Represents a single stage (1..10) inside a Conquest Campaign Chapter.
class ConquestStage {
  final int chapterId;
  final int stageNumber;
  final String title;
  final String hijriDate;
  final String microLore;
  final String fullStory;

  /// Normalized map coordinates `(0..1, 0..1)` relative to the chapter biome canvas.
  final double x;
  final double y;

  final bool isBoss;
  final bool isLandmark;
  final int chestCoins;

  final String? bossTitleId;
  final String? bossTitleName;
  final String? bossScrollId;
  final String? bossScrollTitle;

  const ConquestStage({
    required this.chapterId,
    required this.stageNumber,
    required this.title,
    required this.hijriDate,
    required this.microLore,
    required this.fullStory,
    required this.x,
    required this.y,
    this.isBoss = false,
    this.isLandmark = false,
    this.chestCoins = 0,
    this.bossTitleId,
    this.bossTitleName,
    this.bossScrollId,
    this.bossScrollTitle,
  });

  String get stageKey => '${chapterId}_$stageNumber';
  bool get hasChest => chestCoins > 0;
  int get expectedQuestionCount => isBoss ? 8 : 6;
  int get bossShields => isBoss ? 3 : 0;
}

/// Represents one of the 4 historical Conquest Campaign Chapters.
class ConquestChapter {
  final int id;
  final String categoryId;
  final String title;
  final String subtitle;
  final String hijriSpan;
  final String biomeAssetPath;
  final Color? biomeTintColor;
  final BlendMode biomeTintBlendMode;
  final String chapterFrameId;
  final String chapterFrameName;
  final List<ConquestStage> stages;

  const ConquestChapter({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.subtitle,
    required this.hijriSpan,
    required this.biomeAssetPath,
    this.biomeTintColor,
    this.biomeTintBlendMode = BlendMode.modulate,
    required this.chapterFrameId,
    required this.chapterFrameName,
    required this.stages,
  });

  int get maxStars => stages.length * 3;
}

/// Offline / pre-deploy queued stage completion event for idempotent RPC replay.
class PendingStageEvent {
  final String eventId;
  final int chapterId;
  final int stageNumber;
  final int stars;
  final int score;

  const PendingStageEvent({
    required this.eventId,
    required this.chapterId,
    required this.stageNumber,
    required this.stars,
    required this.score,
  });

  Map<String, dynamic> toJson() => {
        'eventId': eventId,
        'chapterId': chapterId,
        'stageNumber': stageNumber,
        'stars': stars,
        'score': score,
      };

  factory PendingStageEvent.fromJson(Map<String, dynamic> json) {
    return PendingStageEvent(
      eventId: (json['eventId'] ?? '').toString(),
      chapterId: (json['chapterId'] as num?)?.toInt() ?? 1,
      stageNumber: (json['stageNumber'] as num?)?.toInt() ?? 1,
      stars: (json['stars'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Offline / pre-deploy queued chest claim for idempotent RPC replay.
class PendingChestClaim {
  final int chapterId;
  final int stageNumber;

  const PendingChestClaim({
    required this.chapterId,
    required this.stageNumber,
  });

  String get key => '${chapterId}_$stageNumber';

  Map<String, dynamic> toJson() => {
        'chapterId': chapterId,
        'stageNumber': stageNumber,
      };

  factory PendingChestClaim.fromJson(Map<String, dynamic> json) {
    return PendingChestClaim(
      chapterId: (json['chapterId'] as num?)?.toInt() ?? 1,
      stageNumber: (json['stageNumber'] as num?)?.toInt() ?? 4,
    );
  }
}

/// Complete player progression state across the 4-chapter Conquest Map.
class ConquestProgress {
  static const int minStarsToUnlockNextChapter = 18;

  final int highestChapterUnlocked;
  final Map<String, int> stageStars;
  final Map<String, int> stageBestScores;
  final Set<String> claimedChests;
  final Set<String> unlockedTitles;
  final Set<String> unlockedFrames;
  final Set<String> unlockedScrolls;
  final List<PendingStageEvent> pendingStageEvents;
  final List<PendingChestClaim> pendingChestClaims;

  const ConquestProgress({
    this.highestChapterUnlocked = 1,
    this.stageStars = const {},
    this.stageBestScores = const {},
    this.claimedChests = const {},
    this.unlockedTitles = const {},
    this.unlockedFrames = const {},
    this.unlockedScrolls = const {},
    this.pendingStageEvents = const [],
    this.pendingChestClaims = const [],
  });

  factory ConquestProgress.initial() => const ConquestProgress();

  int starsForStage(int chapterId, int stageNumber) =>
      stageStars['${chapterId}_$stageNumber'] ?? 0;

  int bestScoreForStage(int chapterId, int stageNumber) =>
      stageBestScores['${chapterId}_$stageNumber'] ?? 0;

  bool isChestClaimed(int chapterId, int stageNumber) =>
      claimedChests.contains('${chapterId}_$stageNumber');

  int starsInChapter(int chapterId) {
    var total = 0;
    for (var s = 1; s <= 10; s++) {
      total += starsForStage(chapterId, s);
    }
    return total;
  }

  int get totalStars {
    var total = 0;
    for (final v in stageStars.values) {
      total += v.clamp(0, 3);
    }
    return total;
  }

  bool get hasPendingSync =>
      pendingStageEvents.isNotEmpty || pendingChestClaims.isNotEmpty;

  /// Merges two progress snapshots losslessly using `GREATEST` for stars/scores
  /// and `Set Union` for chests, titles, frames, and historical scrolls.
  ConquestProgress mergeWith(ConquestProgress other) {
    final mergedStars = Map<String, int>.from(stageStars);
    for (final e in other.stageStars.entries) {
      final cur = mergedStars[e.key] ?? 0;
      if (e.value > cur) mergedStars[e.key] = e.value.clamp(0, 3);
    }

    final mergedScores = Map<String, int>.from(stageBestScores);
    for (final e in other.stageBestScores.entries) {
      final cur = mergedScores[e.key] ?? 0;
      if (e.value > cur) mergedScores[e.key] = e.value;
    }

    final mergedChests = <String>{...claimedChests, ...other.claimedChests};
    final mergedTitles = <String>{...unlockedTitles, ...other.unlockedTitles};
    final mergedFrames = <String>{...unlockedFrames, ...other.unlockedFrames};
    final mergedScrolls = <String>{...unlockedScrolls, ...other.unlockedScrolls};

    final computedHighest = _computeHighestUnlocked(
      mergedStars,
      highestChapterUnlocked > other.highestChapterUnlocked
          ? highestChapterUnlocked
          : other.highestChapterUnlocked,
    );

    final seenEvents = <String>{};
    final mergedEvents = <PendingStageEvent>[];
    for (final ev in [...pendingStageEvents, ...other.pendingStageEvents]) {
      if (ev.eventId.isNotEmpty && seenEvents.add(ev.eventId)) {
        mergedEvents.add(ev);
      }
    }

    final seenChests = <String>{};
    final mergedPendingChests = <PendingChestClaim>[];
    for (final pc in [...pendingChestClaims, ...other.pendingChestClaims]) {
      if (seenChests.add(pc.key)) {
        mergedPendingChests.add(pc);
      }
    }

    return ConquestProgress(
      highestChapterUnlocked: computedHighest,
      stageStars: mergedStars,
      stageBestScores: mergedScores,
      claimedChests: mergedChests,
      unlockedTitles: mergedTitles,
      unlockedFrames: mergedFrames,
      unlockedScrolls: mergedScrolls,
      pendingStageEvents: mergedEvents,
      pendingChestClaims: mergedPendingChests,
    );
  }

  static int _computeHighestUnlocked(Map<String, int> stars, int currentMax) {
    var highest = currentMax.clamp(1, 4);
    for (var ch = 1; ch < 4; ch++) {
      final boss10 = stars['${ch}_10'] ?? 0;
      var chStars = 0;
      for (var s = 1; s <= 10; s++) {
        chStars += stars['${ch}_$s'] ?? 0;
      }
      if (boss10 >= 1 && chStars >= minStarsToUnlockNextChapter) {
        if (ch + 1 > highest) highest = ch + 1;
      }
    }
    return highest.clamp(1, 4);
  }

  ConquestProgress copyWith({
    int? highestChapterUnlocked,
    Map<String, int>? stageStars,
    Map<String, int>? stageBestScores,
    Set<String>? claimedChests,
    Set<String>? unlockedTitles,
    Set<String>? unlockedFrames,
    Set<String>? unlockedScrolls,
    List<PendingStageEvent>? pendingStageEvents,
    List<PendingChestClaim>? pendingChestClaims,
  }) {
    return ConquestProgress(
      highestChapterUnlocked:
          highestChapterUnlocked ?? this.highestChapterUnlocked,
      stageStars: stageStars ?? this.stageStars,
      stageBestScores: stageBestScores ?? this.stageBestScores,
      claimedChests: claimedChests ?? this.claimedChests,
      unlockedTitles: unlockedTitles ?? this.unlockedTitles,
      unlockedFrames: unlockedFrames ?? this.unlockedFrames,
      unlockedScrolls: unlockedScrolls ?? this.unlockedScrolls,
      pendingStageEvents: pendingStageEvents ?? this.pendingStageEvents,
      pendingChestClaims: pendingChestClaims ?? this.pendingChestClaims,
    );
  }

  Map<String, dynamic> toJson() => {
        'highestChapterUnlocked': highestChapterUnlocked,
        'stageStars': stageStars,
        'stageBestScores': stageBestScores,
        'claimedChests': claimedChests.toList(),
        'unlockedTitles': unlockedTitles.toList(),
        'unlockedFrames': unlockedFrames.toList(),
        'unlockedScrolls': unlockedScrolls.toList(),
        'pendingStageEvents':
            pendingStageEvents.map((e) => e.toJson()).toList(),
        'pendingChestClaims':
            pendingChestClaims.map((e) => e.toJson()).toList(),
      };

  factory ConquestProgress.fromJson(Map<String, dynamic> json) {
    final rawStars = json['stageStars'] ?? json['stage_stars'];
    final rawScores = json['stageBestScores'] ?? json['stage_best_scores'];
    final rawChests = json['claimedChests'] ?? json['claimed_chests'];
    final rawTitles = json['unlockedTitles'] ?? json['unlocked_titles'];
    final rawFrames = json['unlockedFrames'] ?? json['unlocked_frames'];
    final rawScrolls = json['unlockedScrolls'] ?? json['unlocked_scrolls'];
    final rawEvents = json['pendingStageEvents'];
    final rawPendingChests = json['pendingChestClaims'];

    final stars = <String, int>{};
    if (rawStars is Map) {
      for (final e in rawStars.entries) {
        stars[e.key.toString()] = (e.value as num?)?.toInt().clamp(0, 3) ?? 0;
      }
    }

    final scores = <String, int>{};
    if (rawScores is Map) {
      for (final e in rawScores.entries) {
        scores[e.key.toString()] = (e.value as num?)?.toInt() ?? 0;
      }
    }

    Set<String> parseStringSet(dynamic raw) {
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toSet();
      }
      return <String>{};
    }

    return ConquestProgress(
      highestChapterUnlocked: ((json['highestChapterUnlocked'] ??
                  json['highest_chapter_unlocked']) as num?)
              ?.toInt()
              .clamp(1, 4) ??
          1,
      stageStars: stars,
      stageBestScores: scores,
      claimedChests: parseStringSet(rawChests),
      unlockedTitles: parseStringSet(rawTitles),
      unlockedFrames: parseStringSet(rawFrames),
      unlockedScrolls: parseStringSet(rawScrolls),
      pendingStageEvents: rawEvents is List
          ? rawEvents
              .whereType<Map>()
              .map((m) =>
                  PendingStageEvent.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      pendingChestClaims: rawPendingChests is List
          ? rawPendingChests
              .whereType<Map>()
              .map((m) =>
                  PendingChestClaim.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
    );
  }
}

/// Summary returned immediately after recording a stage battle completion.
class ConquestStageOutcome {
  final int chapterId;
  final int stageNumber;
  final int starsEarned;
  final int bestStars;
  final int coinsAwarded;
  final int scoreAdded;
  final bool isFirstClear;
  final bool passed;
  final String? newlyUnlockedTitle;
  final String? newlyUnlockedScroll;
  final String? newlyUnlockedFrame;
  final int? newlyUnlockedChapter;

  const ConquestStageOutcome({
    required this.chapterId,
    required this.stageNumber,
    required this.starsEarned,
    required this.bestStars,
    required this.coinsAwarded,
    required this.scoreAdded,
    required this.isFirstClear,
    required this.passed,
    this.newlyUnlockedTitle,
    this.newlyUnlockedScroll,
    this.newlyUnlockedFrame,
    this.newlyUnlockedChapter,
  });
}

/// Result of attempting to open a floating stage treasure chest (`4 / 7 / 10`).
class ConquestChestOutcome {
  final bool success;
  final int coinsAwarded;
  final bool alreadyClaimed;
  final String message;

  const ConquestChestOutcome({
    required this.success,
    this.coinsAwarded = 0,
    this.alreadyClaimed = false,
    this.message = '',
  });
}
