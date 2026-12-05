import 'puzzle_payload_models.dart';

export 'puzzle_payload_models.dart';

class Question {
  final String id;
  final String categoryId;
  final int levelNumber;
  final String questionText;
  final List<String> options;
  final int correctAnswerIndex;
  final String? explanation;
  final String syncScope;
  final bool isVisible;
  final QuestionType questionType;
  final Map<String, dynamic> puzzlePayload;
  final int minVersionCode;

  Question({
    required this.id,
    required this.categoryId,
    required this.levelNumber,
    required this.questionText,
    required this.options,
    required this.correctAnswerIndex,
    this.explanation,
    this.syncScope = 'solo_only',
    this.isVisible = true,
    this.questionType = QuestionType.mcq,
    this.puzzlePayload = const <String, dynamic>{},
    this.minVersionCode = 1,
  });

  /// True when this item uses one of the Plan 22 interactive puzzle modes
  /// and carries a non-empty typed payload.
  bool get isInteractivePuzzle =>
      questionType != QuestionType.mcq && puzzlePayload.isNotEmpty;

  WordWheelPayload? get wordWheelPayload {
    if (questionType != QuestionType.wordWheel || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = WordWheelPayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  MiniCrosswordPayload? get miniCrosswordPayload {
    if (questionType != QuestionType.miniCrossword || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = MiniCrosswordPayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  LetterTilesPayload? get letterTilesPayload {
    if (questionType != QuestionType.letterTiles || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = LetterTilesPayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  SequenceOrderPayload? get sequenceOrderPayload {
    if (questionType != QuestionType.sequenceOrder || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = SequenceOrderPayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  MatchPairsPayload? get matchPairsPayload {
    if (questionType != QuestionType.matchPairs || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = MatchPairsPayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  TrueFalseSwipePayload? get trueFalseSwipePayload {
    if (questionType != QuestionType.trueFalseSwipe || puzzlePayload.isEmpty) {
      return null;
    }
    final parsed = TrueFalseSwipePayload.fromJson(puzzlePayload);
    return parsed.isValid ? parsed : null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'categoryId': categoryId,
      'levelNumber': levelNumber,
      'questionText': questionText,
      'options': options,
      'correctAnswerIndex': correctAnswerIndex,
      'explanation': explanation,
      'syncScope': syncScope,
      'isVisible': isVisible,
      if (questionType != QuestionType.mcq)
        'questionType': questionType.wireName,
      if (puzzlePayload.isNotEmpty) 'puzzlePayload': puzzlePayload,
      if (minVersionCode > 1) 'minVersionCode': minVersionCode,
    };
  }

  factory Question.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['puzzlePayload'] ?? json['puzzle_payload'];
    final payloadMap = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : const <String, dynamic>{};
    final rawOptions = json['options'];
    return Question(
      id: (json['id'] ?? '').toString(),
      categoryId: (json['categoryId'] ?? json['category_id'] ?? '').toString(),
      levelNumber: ((json['levelNumber'] ?? json['level_number']) as num?)?.toInt() ?? 1,
      questionText: (json['questionText'] ?? json['question_text'] ?? '').toString(),
      options: rawOptions is List
          ? rawOptions.map((e) => e.toString()).toList()
          : const <String>[],
      correctAnswerIndex:
          ((json['correctAnswerIndex'] ?? json['correct_index']) as num?)?.toInt() ?? 0,
      explanation: json['explanation']?.toString(),
      syncScope: (json['syncScope'] ?? json['sync_scope'] ?? 'solo_only').toString(),
      isVisible: json['isVisible'] as bool? ?? json['is_visible'] as bool? ?? true,
      questionType: QuestionType.fromWire(
        (json['questionType'] ?? json['question_type'])?.toString(),
      ),
      puzzlePayload: payloadMap,
      minVersionCode:
          ((json['minVersionCode'] ?? json['min_version_code']) as num?)?.toInt() ?? 1,
    );
  }

  Question copyWith({
    String? id,
    String? categoryId,
    int? levelNumber,
    String? questionText,
    List<String>? options,
    int? correctAnswerIndex,
    String? explanation,
    String? syncScope,
    bool? isVisible,
    QuestionType? questionType,
    Map<String, dynamic>? puzzlePayload,
    int? minVersionCode,
  }) {
    return Question(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      levelNumber: levelNumber ?? this.levelNumber,
      questionText: questionText ?? this.questionText,
      options: options ?? this.options,
      correctAnswerIndex: correctAnswerIndex ?? this.correctAnswerIndex,
      explanation: explanation ?? this.explanation,
      syncScope: syncScope ?? this.syncScope,
      isVisible: isVisible ?? this.isVisible,
      questionType: questionType ?? this.questionType,
      puzzlePayload: puzzlePayload ?? this.puzzlePayload,
      minVersionCode: minVersionCode ?? this.minVersionCode,
    );
  }
}
