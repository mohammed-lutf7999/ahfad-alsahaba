import 'package:ahfad_alsahaba/core/arabic_puzzle_normalizer.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/control/app_feature_flags_model.dart';
import 'package:ahfad_alsahaba/data/models/control/app_release_config_model.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/dynamic_in_app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('M39 ArabicPuzzleNormalizer', () {
    test('strips diacritics & tatweel and unifies alef, teh marbuta & alef maksura', () {
      expect(
        ArabicPuzzleNormalizer.stripDiacritics('خَالِدُ بْنُ الوَلِيدِ'),
        equals('خالد بن الوليد'),
      );
      expect(
        ArabicPuzzleNormalizer.normalizeForMatch('أَبُو بَكْرٍ الصِّدِّيقُ'),
        equals('ابوبكرالصديق'),
      );
      expect(
        ArabicPuzzleNormalizer.normalizeForMatch('مَكَّةُ المُكَرَّمَةُ'),
        equals(ArabicPuzzleNormalizer.normalizeForMatch('مكه المكرمه')),
      );
      expect(
        ArabicPuzzleNormalizer.normalizeForMatch('مُوسَى'),
        equals(ArabicPuzzleNormalizer.normalizeForMatch('موسي')),
      );
      expect(
        ArabicPuzzleNormalizer.matchesAny('أحد', ['أُحُد', 'غزوة أحد']),
        isTrue,
      );
    });

    test('validates letter multiset formability for WordWheel and LetterTiles', () {
      expect(
        ArabicPuzzleNormalizer.isWordFormableFromLetters(
          'خالد',
          ['خ', 'ا', 'ل', 'د', 'ب', 'ر'],
        ),
        isTrue,
      );
      expect(
        ArabicPuzzleNormalizer.isWordFormableFromLetters(
          'مكة',
          ['م', 'ك', 'ه', 'ر'],
        ),
        isTrue,
      );
      // Missing duplicate letter: 'بدرر' needs two 'ر'
      expect(
        ArabicPuzzleNormalizer.isWordFormableFromLetters(
          'بدرر',
          ['ب', 'د', 'ر', 'ا'],
        ),
        isFalse,
      );
    });
  });

  group('M39 Polymorphic Question & Puzzle Payload Models', () {
    test('legacy MCQ JSON remains 100% backward-compatible with default QuestionType.mcq', () {
      final legacy = Question.fromJson({
        'id': 'q1_1',
        'categoryId': 'quran',
        'levelNumber': 1,
        'questionText': 'ما هي أطول سورة في القرآن الكريم؟',
        'options': ['البقرة', 'آل عمران', 'النساء', 'المائدة'],
        'correctAnswerIndex': 0,
      });

      expect(legacy.questionType, equals(QuestionType.mcq));
      expect(legacy.isInteractivePuzzle, isFalse);
      expect(legacy.minVersionCode, equals(1));
      expect(legacy.toJson().containsKey('questionType'), isFalse);
    });

    test('WordWheel, LetterTiles, SequenceOrder, MatchPairs, TrueFalseSwipe parse & validate cleanly', () {
      final wheelQ = Question.fromJson({
        'id': 'ww_1',
        'category_id': 'sahaba',
        'level_number': 1,
        'question_text': 'سيف الله المسلول',
        'options': ['خالد', 'عمرو', 'سعد', 'طارق'],
        'correct_index': 0,
        'question_type': 'word_wheel',
        'min_version_code': 29,
        'puzzle_payload': {
          'target_word': 'خالد',
          'wheel_letters': ['خ', 'ا', 'ل', 'د', 'ب', 'ر'],
          'bonus_words': ['خال'],
        },
      });
      expect(wheelQ.isInteractivePuzzle, isTrue);
      expect(wheelQ.wordWheelPayload, isNotNull);
      expect(wheelQ.wordWheelPayload!.targetWord, equals('خالد'));
      expect(wheelQ.minVersionCode, equals(29));

      final tilesQ = Question(
        id: 'lt_1',
        categoryId: 'quran',
        levelNumber: 2,
        questionText: 'أطول سورة في القرآن',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.letterTiles,
        puzzlePayload: const LetterTilesPayload(
          targetWord: 'البقرة',
          tiles: ['ا', 'ل', 'ب', 'ق', 'ر', 'ة', 'م', 'س'],
        ).toJson(),
      );
      expect(tilesQ.letterTilesPayload, isNotNull);
      expect(tilesQ.letterTilesPayload!.isValid, isTrue);

      final seqQ = Question(
        id: 'seq_1',
        categoryId: 'hadith',
        levelNumber: 1,
        questionText: 'رتّب الحديث الشريف',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.sequenceOrder,
        puzzlePayload: const SequenceOrderPayload(
          segments: ['إنما الأعمال', 'بالنيات', 'وإنما لكل امرئ', 'ما نوى'],
          reference: 'متفق عليه',
        ).toJson(),
      );
      expect(seqQ.sequenceOrderPayload, isNotNull);
      expect(seqQ.sequenceOrderPayload!.segments.length, equals(4));

      final pairsQ = Question(
        id: 'mp_1',
        categoryId: 'sahaba',
        levelNumber: 3,
        questionText: 'صل الصحابي بلقبه',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.matchPairs,
        puzzlePayload: const MatchPairsPayload(
          pairs: [
            MatchPairItem(id: '1', left: 'خالد', right: 'سيف الله'),
            MatchPairItem(id: '2', left: 'أبو عبيدة', right: 'أمين الأمة'),
            MatchPairItem(id: '3', left: 'عثمان', right: 'ذو النورين'),
          ],
          timeLimitSeconds: 25,
        ).toJson(),
      );
      expect(pairsQ.matchPairsPayload, isNotNull);
      expect(pairsQ.matchPairsPayload!.pairs.length, equals(3));

      final swipeQ = Question(
        id: 'tf_1',
        categoryId: 'seerah',
        levelNumber: 1,
        questionText: 'صح أم خطأ؟',
        options: const [],
        correctAnswerIndex: 0,
        questionType: QuestionType.trueFalseSwipe,
        puzzlePayload: const TrueFalseSwipePayload(
          statement: 'وقعت غزوة بدر الكبرى في السنة الثانية للهجرة',
          isTrue: true,
          correctionNote: 'وقعت في 17 رمضان سنة 2 هـ',
        ).toJson(),
      );
      expect(swipeQ.trueFalseSwipePayload, isNotNull);
      expect(swipeQ.trueFalseSwipePayload!.isTrue, isTrue);
    });

    test('MiniCrosswordPayload validates intersecting letters and rejects conflicts', () {
      // Valid 5x5: 'بدر' across at (0,0..2) intersects 'دار' down at (0..2,1) on 'د'
      const validCross = MiniCrosswordPayload(
        rows: 5,
        cols: 5,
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
      );
      expect(validCross.isValid, isTrue);
      final grid = validCross.buildSolvedGrid()!;
      expect(grid[0][0], equals('ب'));
      expect(grid[0][1], equals('د'));
      expect(grid[1][1], equals('ا'));
      expect(grid[2][1], equals('ر'));

      // Conflicting intersection at (0,1): 'د' vs 'م'
      const invalidCross = MiniCrosswordPayload(
        rows: 5,
        cols: 5,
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
            word: 'مكة',
            clue: 'أم القرى',
            row: 0,
            col: 1,
            isAcross: false,
          ),
        ],
      );
      expect(invalidCross.isValid, isFalse);
      expect(invalidCross.buildSolvedGrid(), isNull);
    });

    test('AppFeatureFlags exposes puzzle_oasis and multi_mode_puzzles with safe defaults', () {
      const defaults = AppFeatureFlags();
      expect(defaults.isEnabled('puzzle_oasis'), isTrue);
      expect(defaults.isEnabled('multi_mode_puzzles'), isTrue);

      final toggled = AppFeatureFlags.fromJson({
        'puzzle_oasis': false,
        'multi_mode_puzzles': true,
      });
      expect(toggled.puzzleOasis, isFalse);
      expect(toggled.isEnabled('puzzle_oasis'), isFalse);
      expect(toggled.multiModePuzzles, isTrue);
      expect(toggled.toJson()['puzzle_oasis'], isFalse);
    });
  });

  group('M39 DynamicInAppUpdateService (Dual Play Core + Remote Config)', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefsService.init(forceReload: true);
      DynamicInAppUpdateService.instance.resetForTesting();
    });

    test('auto-discovers Play Store update even when admin forgot to bump latest_version_code', () async {
      DynamicInAppUpdateService.instance.playStoreProbeOverride = () async =>
          const PlayStoreUpdateProbe(
            sourceKnown: true,
            updateAvailable: true,
            availableVersionCode: 29,
          );

      const staleRemote = AppReleaseConfig(
        minVersionCode: 1,
        latestVersionCode: 25,
        latestVersionName: '1.3.1',
      );
      final decision = await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: staleRemote,
        currentVersionCode: 28,
      );

      expect(decision.shouldPrompt, isTrue);
      expect(decision.discoveredViaPlayCore, isTrue);
      expect(decision.effectiveConfig.latestVersionCode, equals(29));
    });

    test('suppresses premature optional prompt when admin bumped latest_version_code before Play approval', () async {
      DynamicInAppUpdateService.instance.playStoreProbeOverride = () async =>
          const PlayStoreUpdateProbe(
            sourceKnown: true,
            updateAvailable: false,
            availableVersionCode: 28,
          );

      const earlyRemote = AppReleaseConfig(
        minVersionCode: 1,
        latestVersionCode: 29,
        latestVersionName: '1.5.0',
      );
      final decision = await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: earlyRemote,
        currentVersionCode: 28,
      );

      expect(decision.shouldPrompt, isFalse);
      expect(decision.suppressedPrematureRemote, isTrue);
    });

    test('falls back gracefully to remoteConfig when Play Core is unavailable (sideloaded/tests) and honors 6h probe cooldown', () async {
      var probeCalls = 0;
      var fakeNow = DateTime.utc(2026, 12, 5, 12, 0, 0);
      DynamicInAppUpdateService.instance.clockOverride = () => fakeNow;
      DynamicInAppUpdateService.instance.playStoreProbeOverride = () async {
        probeCalls++;
        return const PlayStoreUpdateProbe(
          sourceKnown: true,
          updateAvailable: true,
          availableVersionCode: 30,
        );
      };

      const cfg = AppReleaseConfig(minVersionCode: 1, latestVersionCode: 28);
      final d1 = await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: cfg,
        currentVersionCode: 28,
      );
      expect(d1.shouldPrompt, isTrue);
      expect(probeCalls, equals(1));

      // Second call 1 hour later -> uses cached Play Core probe without re-probing
      fakeNow = fakeNow.add(const Duration(hours: 1));
      final d2 = await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: cfg,
        currentVersionCode: 28,
      );
      expect(d2.shouldPrompt, isTrue);
      expect(probeCalls, equals(1));

      // Third call 7 hours later -> refreshes Play Core probe cleanly
      fakeNow = fakeNow.add(const Duration(hours: 6));
      await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: cfg,
        currentVersionCode: 28,
      );
      expect(probeCalls, equals(2));

      // Unavailable Play Core fallback -> uses remoteConfig directly
      DynamicInAppUpdateService.instance.resetForTesting();
      DynamicInAppUpdateService.instance.playStoreProbeOverride = () async =>
          const PlayStoreUpdateProbe.unavailable();
      final fallbackDecision =
          await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: const AppReleaseConfig(
          minVersionCode: 1,
          latestVersionCode: 29,
        ),
        currentVersionCode: 28,
      );
      expect(fallbackDecision.shouldPrompt, isTrue);

      // Play Core throws PlatformException on direct/sideloaded APK -> silent fallback to app_release_config
      DynamicInAppUpdateService.instance.resetForTesting();
      DynamicInAppUpdateService.instance.playStoreProbeOverride = () async {
        throw Exception('ERROR_APP_NOT_OWNED: sideloaded APK');
      };
      final exceptionFallback =
          await DynamicInAppUpdateService.instance.resolveOptionalUpdate(
        remoteConfig: const AppReleaseConfig(
          minVersionCode: 1,
          latestVersionCode: 29,
        ),
        currentVersionCode: 28,
      );
      expect(exceptionFallback.shouldPrompt, isTrue);
      expect(exceptionFallback.suppressedPrematureRemote, isFalse);
    });
  });
}
