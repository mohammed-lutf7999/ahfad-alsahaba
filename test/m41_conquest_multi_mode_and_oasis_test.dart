import 'dart:convert';
import 'dart:io';

import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_chapters_catalog.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_models.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/models/puzzle_oasis_models.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/conquest/conquest_campaign_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/data/services/puzzle_oasis_service.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_battle_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/widgets/conquest_battle_question_card.dart';
import 'package:ahfad_alsahaba/ui/screens/puzzles/puzzle_oasis_hub_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/puzzles/puzzle_play_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap360Rtl(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: const [AppCustomTheme.andalusianGold],
    ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'sound_enabled': false,
      'vibration_enabled': false,
    });
    await SharedPrefsService.init(forceReload: true);
    AppControlService.instance.featureFlagsNotifier.value =
        const AppFeatureFlags();
    final p = PlayerProfile(
      id: 'oasis_tester_01',
      name: 'فارس الواحة',
      coins: 100,
    );
    await SharedPrefsService.saveProfilesJson(PlayerProfile.profilesToJson([p]));
    await SharedPrefsService.setActiveProfileId(p.id);
    await ProfileService.instance.init();
    await PuzzleOasisService.instance.clearLocalState(allProfiles: true);
  });

  group('M41 — 40-Stage Conquest Multi-Mode Content Integrity', () {
    test(
      'ALL 40 stages (Ch1..Ch4) have >=2 valid interactive puzzles, Bosses have valid MiniCrosswords, and 100% keep MCQ fallback',
      () {
        var totalStages = 0;
        var totalInteractive = 0;
        var bossCrosswords = 0;
        final seenModes = <QuestionType>{};

        for (var ch = 1; ch <= 4; ch++) {
          final file = File('assets/questions/campaign_ch$ch.json');
          expect(file.existsSync(), isTrue, reason: 'Missing campaign_ch$ch.json');
          final map = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
          final levels = map['levels'] as Map<String, dynamic>;
          expect(levels.length, 10, reason: 'Ch$ch must have 10 stages');

          for (var s = 1; s <= 10; s++) {
            totalStages++;
            final rawList = levels['$s'] as List;
            var stageInteractive = 0;
            var stageHasCrossword = false;

            for (final raw in rawList) {
              final q = Question.fromJson(Map<String, dynamic>.from(raw as Map));
              // Every single Conquest question MUST keep a valid 4-option MCQ fallback
              expect(q.options.length, 4, reason: '${q.id} missing 4 MCQ fallback options');
              expect(q.correctAnswerIndex, inInclusiveRange(0, 3), reason: '${q.id} invalid correct index');

              if (q.isInteractivePuzzle) {
                stageInteractive++;
                totalInteractive++;
                seenModes.add(q.questionType);
                switch (q.questionType) {
                  case QuestionType.wordWheel:
                    expect(q.wordWheelPayload, isNotNull, reason: '${q.id} invalid wordWheel');
                    expect(q.wordWheelPayload!.isValid, isTrue);
                    break;
                  case QuestionType.miniCrossword:
                    expect(q.miniCrosswordPayload, isNotNull, reason: '${q.id} invalid miniCrossword');
                    expect(q.miniCrosswordPayload!.buildSolvedGrid(), isNotNull);
                    stageHasCrossword = true;
                    bossCrosswords++;
                    break;
                  case QuestionType.letterTiles:
                    expect(q.letterTilesPayload, isNotNull, reason: '${q.id} invalid letterTiles');
                    expect(q.letterTilesPayload!.isValid, isTrue);
                    break;
                  case QuestionType.sequenceOrder:
                    expect(q.sequenceOrderPayload, isNotNull, reason: '${q.id} invalid sequenceOrder');
                    expect(q.sequenceOrderPayload!.isValid, isTrue);
                    break;
                  case QuestionType.matchPairs:
                    expect(q.matchPairsPayload, isNotNull, reason: '${q.id} invalid matchPairs');
                    expect(q.matchPairsPayload!.isValid, isTrue);
                    break;
                  case QuestionType.trueFalseSwipe:
                    expect(q.trueFalseSwipePayload, isNotNull, reason: '${q.id} invalid trueFalseSwipe');
                    expect(q.trueFalseSwipePayload!.isValid, isTrue);
                    break;
                  case QuestionType.mcq:
                    break;
                }
              }
            }

            expect(
              stageInteractive,
              greaterThanOrEqualTo(2),
              reason: 'Ch$ch S$s must contain >= 2 interactive puzzles',
            );
            if (s == 5 || s == 10) {
              expect(
                stageHasCrossword,
                isTrue,
                reason: 'Boss Ch$ch S$s must include a MiniCrossword puzzle',
              );
            }
          }
        }

        expect(totalStages, 40);
        expect(totalInteractive, 88);
        expect(bossCrosswords, 8);
        expect(seenModes.length, 6);
      },
    );
  });

  group('M41 — Islamic Word Oasis Pack, Anti-Inflation Economy & Monotonic Merge', () {
    test('oasis_core_pack.json loads 18 multi-domain stages / 60 validated puzzles across all 6 modes', () async {
      await PuzzleOasisService.instance.init(forceReload: true);
      final stages = PuzzleOasisService.instance.stages;
      expect(stages.length, 18);

      var totalPuzzles = 0;
      final modes = <QuestionType>{};
      final allText = StringBuffer();
      for (final stage in stages) {
        modes.add(stage.primaryMode);
        allText
          ..write(stage.title)
          ..write(' ')
          ..write(stage.subtitle)
          ..write(' ');
        expect(stage.questions, isNotEmpty);
        for (final q in stage.questions) {
          totalPuzzles++;
          expect(q.isInteractivePuzzle, isTrue, reason: '${q.id} must be interactive');
        }
      }
      expect(totalPuzzles, 60);
      expect(modes.length, 6);
      final joined = allText.toString();
      expect(joined, contains('العلوم والفضاء'));
      expect(joined, contains('الجغرافيا'));
      expect(joined, contains('اللغة'));
      expect(joined, contains('إسلاميات'));
    });

    test('Anti-inflation economy: first clear + daily bonus once, 3★ upgrade bonus once, 0 on 3★ replay', () async {
      final service = PuzzleOasisService.instance;
      service.clock = () => DateTime.utc(2026, 12, 5, 10, 0);
      await service.init(forceReload: true);

      final stage = service.stages.first; // rewardDinars = 25
      final initialCoins = ProfileService.instance.activeProfile!.coins;

      // 1. First pass with 2★ (3/4 correct) + daily bonus (+25)
      final first = await service.recordStageCompletion(
        stage: stage,
        correctCount: 3,
        totalQuestions: 4,
        elapsedMs: 12000,
        isDailyAttempt: true,
      );
      expect(first.starsEarned, 2);
      expect(first.isFirstClear, isTrue);
      expect(first.isDailyBonusAwarded, isTrue);
      expect(first.dinarsAwarded, stage.rewardDinars + PuzzleOasisService.dailyBonusDinars);
      expect(ProfileService.instance.activeProfile!.coins, initialCoins + first.dinarsAwarded);
      expect(service.state.dailyStreak, 1);

      // 2. Upgrade 2★ -> 3★ on same day: awards ONLY +15 mastery upgrade (no replay/daily inflation!)
      final upgrade = await service.recordStageCompletion(
        stage: stage,
        correctCount: 4,
        totalQuestions: 4,
        elapsedMs: 9000,
        isDailyAttempt: true,
      );
      expect(upgrade.starsEarned, 3);
      expect(upgrade.isFirstClear, isFalse);
      expect(upgrade.isDailyBonusAwarded, isFalse);
      expect(upgrade.dinarsAwarded, PuzzleOasisService.masteryUpgradeBonusDinars);

      // 3. Replay at 3★: strictly 0 dinars (zero infinite coin farming)
      final replay = await service.recordStageCompletion(
        stage: stage,
        correctCount: 4,
        totalQuestions: 4,
        elapsedMs: 8000,
        isDailyAttempt: true,
      );
      expect(replay.dinarsAwarded, 0);
      expect(service.state.stages[stage.id]?.bestMs, 8000);
    });

    test('OasisProfileState.mergeMonotonic preserves GREATEST stars/streak and MIN bestMs', () {
      const local = OasisProfileState(
        stages: {
          'oasis_wheel_1': OasisStageProgress(stars: 2, bestMs: 15000),
          'oasis_cw_1': OasisStageProgress(stars: 3, bestMs: 20000),
        },
        dailyStreak: 3,
        lastDailyDate: '2026-12-04',
        totalSolved: 20,
      );
      const remote = OasisProfileState(
        stages: {
          'oasis_wheel_1': OasisStageProgress(stars: 3, bestMs: 11000),
          'oasis_tf_1': OasisStageProgress(stars: 1, bestMs: 9000),
        },
        dailyStreak: 5,
        lastDailyDate: '2026-12-05',
        totalSolved: 15,
      );

      final merged = local.mergeMonotonic(remote);
      expect(merged.starsForStage('oasis_wheel_1'), 3);
      expect(merged.stages['oasis_wheel_1']!.bestMs, 11000);
      expect(merged.starsForStage('oasis_cw_1'), 3);
      expect(merged.starsForStage('oasis_tf_1'), 1);
      expect(merged.dailyStreak, 5);
      expect(merged.lastDailyDate, '2026-12-05');
      expect(merged.totalSolved, 20);
      expect(merged.totalStars, 7);

      // Newer date after missed days resets streak truthfully (1 instead of frozen 5)
      const afterGap = OasisProfileState(
        stages: {'oasis_wheel_1': OasisStageProgress(stars: 2, bestMs: 14000)},
        dailyStreak: 1,
        lastDailyDate: '2026-12-10',
        totalSolved: 21,
      );
      final resetMerged = merged.mergeMonotonic(afterGap);
      expect(resetMerged.lastDailyDate, '2026-12-10');
      expect(resetMerged.dailyStreak, 1);
      expect(resetMerged.starsForStage('oasis_wheel_1'), 3);
      expect(resetMerged.totalStars, 7);
    });
  });

  group('M41 — 360dp RTL Widget Tests (Conquest Multi-Mode & Oasis Hub/Play)', () {
    testWidgets('PuzzleOasisHubScreen renders 18 stages, Daily card, and filters cleanly at 360dp RTL', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => PuzzleOasisService.instance.init(forceReload: true));
      await tester.pumpWidget(_wrap360Rtl(const PuzzleOasisHubScreen()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('واحة الألغاز والمعرفة'), findsOneWidget);
      expect(find.byKey(const ValueKey('oasis_daily_play_btn')), findsOneWidget);

      // Filter by Mini Crossword -> scroll chip into view and tap
      final cwChip = find.byKey(const ValueKey('oasis_filter_mini_crossword'));
      await tester.ensureVisible(cwChip);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(cwChip);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('oasis_stage_oasis_cw_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('oasis_stage_oasis_wheel_1')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PuzzlePlayScreen completes a full 4-puzzle Oasis True/False stage and credits coins', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() => PuzzleOasisService.instance.init(forceReload: true));
      final tfStage = PuzzleOasisService.instance.stages
          .firstWhere((s) => s.id == 'oasis_tf_1');
      final coinsBefore = ProfileService.instance.activeProfile!.coins;

      await tester.pumpWidget(_wrap360Rtl(PuzzlePlayScreen(stage: tfStage)));
      await tester.pump(const Duration(milliseconds: 200));

      // Solve all 4 cards (true, false, true, false)
      for (final q in tfStage.questions) {
        final isTrue = q.trueFalseSwipePayload!.isTrue;
        final btnKey = ValueKey(
          isTrue ? 'true_false_btn_true' : 'true_false_btn_false',
        );
        await tester.ensureVisible(find.byKey(btnKey));
        await tester.tap(find.byKey(btnKey));
        await tester.pump(const Duration(milliseconds: 250));

        final nextBtn = find.byKey(const ValueKey('oasis_next_puzzle_btn'));
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(find.byKey(const ValueKey('oasis_done_btn')), findsOneWidget);
      expect(
        ProfileService.instance.activeProfile!.coins,
        greaterThan(coinsBefore),
      );
      expect(PuzzleOasisService.instance.state.starsForStage('oasis_tf_1'), 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ConquestBattleScreen & ConquestBattleQuestionCard load and render Ch1 S1 interactive puzzles at 360dp RTL', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final loaded = await tester.runAsync(
        () => ConquestCampaignService.instance.loadQuestionsForStage(1, 1),
      );
      expect(loaded, isNotNull);
      expect(loaded!.length, 6);
      final wheelQ = loaded.firstWhere((q) => q.questionType == QuestionType.wordWheel);

      // 1. Render ConquestBattleQuestionCard directly on the loaded WordWheel puzzle
      await tester.pumpWidget(
        _wrap360Rtl(
          Scaffold(
            body: ConquestBattleQuestionCard(
              question: wheelQ,
              currentIndex: 0,
              totalQuestions: 6,
              selectedOptionIndex: null,
              isAnswered: false,
              activeQuickCorrection: null,
              onSelectOption: (_) {},
              onPuzzleCompleted: (_) {},
              onNextQuestion: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('عجلة الحروف'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. Render live ConquestBattleScreen for Ch1 S1 with zero overflow
      final ConquestStage ch1s1 = ConquestChaptersCatalog.stageById(1, 1)!;
      await tester.pumpWidget(_wrap360Rtl(ConquestBattleScreen(stage: ch1s1)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    });
  });
}
