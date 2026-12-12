/// لاعب في التحدي التنافسي
class MultiplayerPlayer {
  final String id;              // معرّف فريد (endpoint ID)
  final String name;
  final int avatarIndex;
  final bool isHost;
  int score;
  int correctAnswers;
  int wrongAnswers;
  int totalTimeMs;
  int currentQuestionIndex; // تتبع السؤال الحالي لكل لاعب
  bool hasFinished;         // هل أنهى جميع الأسئلة
  bool isReady;
  bool isConnected;

  MultiplayerPlayer({
    required this.id,
    required this.name,
    required this.avatarIndex,
    this.isHost = false,
    this.score = 0,
    this.correctAnswers = 0,
    this.wrongAnswers = 0,
    this.totalTimeMs = 0,
    this.currentQuestionIndex = 0,
    this.hasFinished = false,
    this.isReady = false,
    this.isConnected = true,
  });

  /// حساب معدل السرعة
  double get averageTimeSeconds => 
      correctAnswers > 0 ? (totalTimeMs / correctAnswers) / 1000 : 0;

  /// إضافة نقاط مع حساب السرعة
  void addScore(int basePoints, int timeMs, bool speedMode) {
    final safeTimeMs = timeMs.clamp(0, 15000);
    if (speedMode) {
      // نقاط أكثر للإجابة الأسرع (max 2x bonus)
      final speedBonus = (1 + (10000 - safeTimeMs.clamp(0, 10000)) / 10000);
      score += (basePoints * speedBonus).round();
    } else {
      score += basePoints;
    }
    correctAnswers++;
    totalTimeMs += safeTimeMs;
  }

  /// تسجيل إجابة خاطئة أو انتهاء الوقت بدقة
  void recordWrongAnswer(int timeMs) {
    wrongAnswers++;
    totalTimeMs += timeMs.clamp(0, 15000);
  }

  /// تصدير إحصاءات اللاعب التفصيلية للمزامنة الدقيقة بين الأجهزة
  Map<String, dynamic> toStatsJson() => {
    'score': score,
    'correctAnswers': correctAnswers,
    'wrongAnswers': wrongAnswers,
    'totalTimeMs': totalTimeMs,
    'currentQuestionIndex': currentQuestionIndex,
    'hasFinished': hasFinished,
  };

  /// تطبيق إحصاءات اللاعب الواردة من المضيف
  void applyStatsJson(Map<String, dynamic> stats) {
    if (stats['score'] is num) score = (stats['score'] as num).toInt();
    if (stats['correctAnswers'] is num) {
      correctAnswers = (stats['correctAnswers'] as num).toInt();
    }
    if (stats['wrongAnswers'] is num) {
      wrongAnswers = (stats['wrongAnswers'] as num).toInt();
    }
    if (stats['totalTimeMs'] is num) {
      totalTimeMs = (stats['totalTimeMs'] as num).toInt();
    }
    if (stats['currentQuestionIndex'] is num) {
      currentQuestionIndex = (stats['currentQuestionIndex'] as num).toInt();
    }
    if (stats['hasFinished'] is bool) {
      hasFinished = stats['hasFinished'] as bool;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'avatarIndex': avatarIndex,
    'isHost': isHost,
    'score': score,
    'correctAnswers': correctAnswers,
    'wrongAnswers': wrongAnswers,
    'totalTimeMs': totalTimeMs,
    'currentQuestionIndex': currentQuestionIndex,
    'hasFinished': hasFinished,
    'isReady': isReady,
    'isConnected': isConnected,
  };

  factory MultiplayerPlayer.fromJson(Map<String, dynamic> json) {
    return MultiplayerPlayer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'لاعب').toString(),
      avatarIndex: (json['avatarIndex'] as num?)?.toInt() ?? 0,
      isHost: json['isHost'] as bool? ?? false,
      score: (json['score'] as num?)?.toInt() ?? 0,
      correctAnswers: (json['correctAnswers'] as num?)?.toInt() ?? 0,
      wrongAnswers: (json['wrongAnswers'] as num?)?.toInt() ?? 0,
      totalTimeMs: (json['totalTimeMs'] as num?)?.toInt() ?? 0,
      isReady: json['isReady'] as bool? ?? false,
      isConnected: json['isConnected'] as bool? ?? true,
    )
      ..currentQuestionIndex = (json['currentQuestionIndex'] as num?)?.toInt() ?? 0
      ..hasFinished = json['hasFinished'] as bool? ?? false;
  }

  MultiplayerPlayer copyWith({
    String? id,
    String? name,
    int? avatarIndex,
    bool? isHost,
    int? score,
    int? correctAnswers,
    int? wrongAnswers,
    int? totalTimeMs,
    int? currentQuestionIndex,
    bool? hasFinished,
    bool? isReady,
    bool? isConnected,
  }) {
    return MultiplayerPlayer(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarIndex: avatarIndex ?? this.avatarIndex,
      isHost: isHost ?? this.isHost,
      score: score ?? this.score,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      wrongAnswers: wrongAnswers ?? this.wrongAnswers,
      totalTimeMs: totalTimeMs ?? this.totalTimeMs,
      currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
      hasFinished: hasFinished ?? this.hasFinished,
      isReady: isReady ?? this.isReady,
      isConnected: isConnected ?? this.isConnected,
    );
  }
}

/// نتيجة التحدي
class ChallengeResult {
  final List<MultiplayerPlayer> players;
  final String winnerId;
  final int totalQuestions;
  final Duration duration;
  final bool isDraw;

  ChallengeResult({
    required this.players,
    required this.winnerId,
    required this.totalQuestions,
    required this.duration,
    this.isDraw = false,
  });

  static int comparePlayers(MultiplayerPlayer a, MultiplayerPlayer b) {
    final scoreCmp = b.score.compareTo(a.score);
    if (scoreCmp != 0) return scoreCmp;
    final correctCmp = b.correctAnswers.compareTo(a.correctAnswers);
    if (correctCmp != 0) return correctCmp;
    return a.totalTimeMs.compareTo(b.totalTimeMs);
  }

  MultiplayerPlayer get winner => players.firstWhere(
    (p) => p.id == winnerId,
    orElse: () => rankedPlayers.first,
  );
  
  List<MultiplayerPlayer> get rankedPlayers {
    final sorted = List<MultiplayerPlayer>.from(players);
    sorted.sort(comparePlayers);
    return sorted;
  }
}
