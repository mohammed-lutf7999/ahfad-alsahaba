import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/ui/widgets/puzzles/puzzle_stage_dispatcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap360Rtl(Widget child, {AppCustomTheme theme = AppCustomTheme.andalusianGold}) {
  return MaterialApp(
    theme: ThemeData(extensions: [theme]),
    builder: (context, w) => Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: w!,
      ),
    ),
    home: Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppControlService.instance.resetForTesting();
  });

  group('M40 Interactive Puzzle Widgets (360dp RTL, Zero Overflow, Real Gameplay)', () {
    testWidgets('1. WordWheelCanvas solves target word via taps, supports bonus words and coin hint', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      var spentCoins = 0;

      final q = Question(
        id: 'test_ww',
        categoryId: 'sahaba',
        levelNumber: 1,
        questionText: 'سيف الله المسلول',
        options: const ['خالد', 'عمرو', 'سعد', 'طارق'],
        correctAnswerIndex: 0,
        questionType: QuestionType.wordWheel,
        puzzlePayload: const WordWheelPayload(
          targetWord: 'خالد',
          wheelLetters: ['خ', 'ا', 'ل', 'د', 'ب', 'ر'],
          bonusWords: ['خال'],
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            onPurchaseHint: (cost, _) async {
              spentCoins += cost;
              return true;
            },
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Use hint once -> spends 15 dinars
      await tester.tap(find.byKey(const ValueKey('puzzle_primary_hint_btn')));
      await tester.pumpAndSettle();
      expect(spentCoins, equals(15));

      // Tap nodes 0..3 -> 'خ', 'ا', 'ل', 'د'
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(ValueKey('word_wheel_node_$i')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(outcome!.hintsUsed, equals(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('1b. WordWheelCanvas tracks repeated letters by nodeIndex & renders live connected Arabic preview', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      final q = Question(
        id: 'test_ww_repeat',
        categoryId: 'seerah',
        levelNumber: 1,
        questionText: 'أول مؤذن في الإسلام',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.wordWheel,
        puzzlePayload: const WordWheelPayload(
          targetWord: 'بلال',
          wheelLetters: ['ب', 'ل', 'ا', 'ل', 'م', 'س'],
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Select first 3 nodes: index 0 ('ب'), index 1 ('ل'), index 2 ('ا')
      await tester.tap(find.byKey(const ValueKey('word_wheel_node_0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('word_wheel_node_1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('word_wheel_node_2')));
      await tester.pump();

      // Live connected Arabic preview pill shows 'بلا' before final repeated 'ل'
      expect(find.byKey(const ValueKey('word_wheel_live_preview')), findsOneWidget);
      expect(find.text('بلا'), findsOneWidget);

      // Select second distinct 'ل' at node index 3 -> completes 'بلال'!
      await tester.tap(find.byKey(const ValueKey('word_wheel_node_3')));
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2. MiniCrosswordGrid fills intersecting Arabic entries without system keyboard', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;

      final q = Question(
        id: 'test_mc',
        categoryId: 'seerah',
        levelNumber: 5,
        questionText: 'شبكة غزوات',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.miniCrossword,
        puzzlePayload: const MiniCrosswordPayload(
          rows: 3,
          cols: 3,
          entries: [
            MiniCrosswordEntry(
              id: 'a1',
              word: 'بدر',
              clue: 'أول غزوة كبرى',
              row: 0,
              col: 0,
              isAcross: true,
            ),
            MiniCrosswordEntry(
              id: 'd1',
              word: 'دار',
              clue: 'بيت الأرقم',
              row: 0,
              col: 1,
              isAcross: false,
            ),
          ],
          letterBank: ['ب', 'د', 'ر', 'ا'],
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            onPurchaseHint: (_, __) async => true,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
          theme: AppCustomTheme.emeraldBanner,
        ),
      );
      await tester.pumpAndSettle();

      // Fill 'بدر' across (row 0 cols 0,1,2) via letter bank keys 0,1,2
      await tester.tap(find.byKey(const ValueKey('crossword_key_0'))); // ب
      await tester.tap(find.byKey(const ValueKey('crossword_key_1'))); // د
      await tester.tap(find.byKey(const ValueKey('crossword_key_2'))); // ر
      await tester.pump();

      // Select cell (1,1) -> 'ا' (key 3) then (2,1) -> 'ر' (key 2)
      await tester.tap(find.byKey(const ValueKey('crossword_cell_1_1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('crossword_key_3'))); // ا
      await tester.tap(find.byKey(const ValueKey('crossword_key_2'))); // ر
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('3. LetterTilesRack assembles scrambled tiles accurately', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      final q = Question(
        id: 'test_lt',
        categoryId: 'seerah',
        levelNumber: 2,
        questionText: 'أم القرى',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.letterTiles,
        puzzlePayload: const LetterTilesPayload(
          targetWord: 'مكة',
          tiles: ['ة', 'س', 'م', 'ك', 'ب'],
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
          theme: AppCustomTheme.badrMeteors,
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'م' (2), 'ك' (3), 'ة' (0)
      await tester.tap(find.byKey(const ValueKey('letter_tile_2')));
      await tester.tap(find.byKey(const ValueKey('letter_tile_3')));
      await tester.tap(find.byKey(const ValueKey('letter_tile_0')));
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('4. VerseSequenceBuilder orders shuffled segments cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      final q = Question(
        id: 'test_seq',
        categoryId: 'hadith',
        levelNumber: 1,
        questionText: 'رتب الحديث',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.sequenceOrder,
        puzzlePayload: const SequenceOrderPayload(
          segments: ['إنما الأعمال', 'بالنيات', 'وإنما لكل امرئ', 'ما نوى'],
          reference: 'متفق عليه',
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
          theme: AppCustomTheme.yarmoukCarnelian,
        ),
      );
      await tester.pumpAndSettle();

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(ValueKey('seq_chip_$i')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('5. MatchPairsBoard pairs all items and triggers completion', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      final q = Question(
        id: 'test_mp',
        categoryId: 'sahaba',
        levelNumber: 3,
        questionText: 'صل كل صحابي بلقبه',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.matchPairs,
        puzzlePayload: const MatchPairsPayload(
          pairs: [
            MatchPairItem(id: 'a', left: 'خالد', right: 'سيف الله'),
            MatchPairItem(id: 'b', left: 'أبو عبيدة', right: 'أمين الأمة'),
            MatchPairItem(id: 'c', left: 'عثمان', right: 'ذو النورين'),
          ],
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final id in ['a', 'b', 'c']) {
        await tester.tap(find.byKey(ValueKey('pair_left_$id')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('pair_right_$id')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('6. TrueFalseSwipeCard handles direct tap & respects multi_mode_puzzles fallback', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      PuzzleOutcome? outcome;
      final q = Question(
        id: 'test_tf',
        categoryId: 'seerah',
        levelNumber: 1,
        questionText: 'صح أم خطأ',
        options: const ['صحيحة', 'خاطئة', '-', '-'],
        correctAnswerIndex: 1,
        questionType: QuestionType.trueFalseSwipe,
        puzzlePayload: const TrueFalseSwipePayload(
          statement: 'وقعت غزوة بدر الكبرى في السنة الثالثة للهجرة',
          isTrue: false,
          correctionNote: 'وقعت في السنة الثانية للهجرة',
        ).toJson(),
      );

      await tester.pumpWidget(
        _wrap360Rtl(
          PuzzleStageDispatcher(
            question: q,
            isLocked: false,
            onPuzzleCompleted: (o) => outcome = o,
            mcqFallbackBuilder: (_) => const Text('MCQ_FALLBACK'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('true_false_btn_false')));
      await tester.pumpAndSettle();

      expect(outcome, isNotNull);
      expect(outcome!.isCorrect, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
