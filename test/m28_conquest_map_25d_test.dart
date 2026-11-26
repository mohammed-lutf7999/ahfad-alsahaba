import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/cms_models.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_chapters_catalog.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_models.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/services/cms_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/conquest/conquest_campaign_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_battle_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_map_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_shader_controller.dart';

void _configureAndroid15PortraitViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  tester.view.padding = const FakeViewPadding(top: 144, bottom: 144);
  tester.view.viewPadding = const FakeViewPadding(top: 144, bottom: 144);
  addTearDown(() {
    tester.view.resetPadding();
    tester.view.resetViewPadding();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<PlayerProfile> _seedPlayerProfile({int initialCoins = 100}) async {
  SharedPreferences.setMockInitialValues({
    'sound_enabled': false,
    'vibration_enabled': false,
    'onboarding_seen': true,
    'has_seen_tutorial': true,
  });
  await SharedPrefsService.init(forceReload: true);
  final profile = PlayerProfile(
    id: 'conquest_tester_01',
    name: 'قائد الفتوحات',
    coins: initialCoins,
    totalScore: 500,
  );
  await SharedPrefsService.saveProfilesJson(
    PlayerProfile.profilesToJson([profile]),
  );
  await SharedPrefsService.setActiveProfileId(profile.id);
  await ProfileService.instance.init();
  ConquestCampaignService.instance.resetForTesting();
  CmsCacheService.instance.resetForTesting();
  await ConquestCampaignService.instance.init(forceReload: true);
  return ProfileService.instance.activeProfile!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    ConquestShaderController.forceFallbackForTesting = true;
    await _seedPlayerProfile();
  });

  tearDown(() {
    ConquestShaderController.forceFallbackForTesting = false;
  });

  group('M28 Plan 13 v2 — Progression, Economy & Cloud Graceful Queue', () {
    test(
      'Enforces sequential stage unlock and Chapter N+1 gate (Boss 10 + >=18/30 stars)',
      () async {
        final svc = ConquestCampaignService.instance;
        expect(svc.isChapterUnlocked(1), isTrue);
        expect(svc.isChapterUnlocked(2), isFalse);
        expect(svc.isStageUnlocked(1, 1), isTrue);
        expect(svc.isStageUnlocked(1, 2), isFalse);

        // Clear stages 1..9 with 1 star each (9 stars total) + Boss 10 with 1 star (10 stars total)
        for (var s = 1; s <= 10; s++) {
          final res = await svc.recordStageResult(
            chapterId: 1,
            stageNumber: s,
            correctCount: 4,
            totalQuestions: 6,
            score: 400,
          );
          expect(res.starsEarned, 1);
          expect(res.passed, isTrue);
        }

        // Boss 10 is cleared, BUT total chapter stars = 10 < 18 => Chapter 2 MUST stay locked!
        expect(svc.progress.starsInChapter(1), 10);
        expect(svc.isChapterUnlocked(2), isFalse);
        expect(svc.starsRemainingToUnlockChapter(2), 8);

        // Upgrade stages 1..4 to 3 stars (+2 stars each => +8 => 18/30 total!)
        ConquestStageOutcome? unlockOutcome;
        for (var s = 1; s <= 4; s++) {
          unlockOutcome = await svc.recordStageResult(
            chapterId: 1,
            stageNumber: s,
            correctCount: 6,
            totalQuestions: 6,
            score: 600,
          );
        }

        expect(svc.progress.starsInChapter(1), 18);
        expect(svc.isChapterUnlocked(2), isTrue);
        expect(svc.isStageUnlocked(2, 1), isTrue);
        expect(unlockOutcome?.newlyUnlockedChapter, 2);
      },
    );

    test(
      'Anti-inflation economy: first pass coins, +30 3★ upgrade once, 0 on 3★ replay, and one-time chests',
      () async {
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;
        // Keep score small so Glory Road level-up coins do not mix with stage coins
        final startCoins = profile.coins;

        // First clear stage 1 with 2 stars (5/6 = 83%) => +75 coins
        final pass1 = await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 5,
          totalQuestions: 6,
          score: 50,
        );
        expect(pass1.starsEarned, 2);
        expect(pass1.coinsAwarded, 75);
        expect(profile.coins, startCoins + 75);

        // Upgrade stage 1 to 3 stars (6/6) => +30 coins ONCE
        final upgrade = await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        expect(upgrade.starsEarned, 3);
        expect(upgrade.coinsAwarded, 30);
        expect(profile.coins, startCoins + 105);

        // Replay already 3★ stage => 0 coins & 0 score delta!
        final replay = await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        expect(replay.coinsAwarded, 0);
        expect(replay.scoreAdded, 0);
        expect(profile.coins, startCoins + 105);

        // Chest on stage 4 BEFORE clearing stage 4 => rejected!
        final earlyChest = await svc.claimChest(1, 4);
        expect(earlyChest.success, isFalse);

        // Clear stage 4 => chest claim yields +250 ONCE, second claim rejected!
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 4,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        final coinsBeforeChest = profile.coins;
        final chest1 = await svc.claimChest(1, 4);
        expect(chest1.success, isTrue);
        expect(chest1.coinsAwarded, 250);
        expect(profile.coins, coinsBeforeChest + 250);

        final chestDup = await svc.claimChest(1, 4);
        expect(chestDup.success, isFalse);
        expect(chestDup.alreadyClaimed, isTrue);
        expect(profile.coins, coinsBeforeChest + 250);
      },
    );

    test(
      'GREATEST + Set Union merge and 30/30 full chapter frame reward',
      () async {
        final svc = ConquestCampaignService.instance;
        for (var s = 1; s <= 10; s++) {
          await svc.recordStageResult(
            chapterId: 1,
            stageNumber: s,
            correctCount: 8,
            totalQuestions: 8,
            score: 1000,
          );
        }

        expect(svc.progress.starsInChapter(1), 30);
        expect(
          svc.progress.unlockedFrames,
          contains('frame_conquest_ch1_hijaz'),
        );
        expect(
          svc.progress.unlockedTitles,
          containsAll(['title_conquest_badr', 'title_conquest_makkah']),
        );
        expect(
          ProfileService.instance.activeProfile!.unlockedItemIds,
          contains('frame_conquest_ch1_hijaz'),
        );

        // Merge with an older cloud snapshot having lower stars & another chest
        final olderCloud = ConquestProgress(
          highestChapterUnlocked: 1,
          stageStars: const {'1_1': 1, '2_1': 2},
          stageBestScores: const {'1_1': 100, '2_1': 800},
          claimedChests: const {'1_7'},
          unlockedTitles: const {'title_conquest_yarmouk'},
        );
        await svc.mergeCloudSnapshot(olderCloud);
        expect(svc.progress.starsForStage(1, 1), 3); // GREATEST kept 3!
        expect(svc.progress.starsForStage(2, 1), 2); // Merged from cloud!
        expect(svc.progress.isChestClaimed(1, 7), isTrue); // Set Union!
        expect(
          svc.progress.unlockedTitles,
          containsAll(['title_conquest_badr', 'title_conquest_yarmouk']),
        );
      },
    );

    test(
      'Graceful Pending Queue catches PGRST202/42883 cleanly without crashing or dropping events',
      () async {
        final svc = ConquestCampaignService.instance;
        var rpcAttempts = 0;
        svc.rpcInvokerOverride = (fn, params) async {
          rpcAttempts++;
          throw const PostgrestException(
            message: 'Could not find function record_conquest_stage_result',
            code: 'PGRST202',
          );
        };

        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 600,
        );
        await svc.flushPendingSync();

        expect(svc.cloudRpcUnavailable, isTrue);
        expect(svc.progress.pendingStageEvents.length, 1);
        expect(rpcAttempts, 1);

        // Subsequent flush does not spam RPC once marked unavailable
        await svc.flushPendingSync();
        expect(rpcAttempts, 1);
      },
    );

    test(
      '024 CMS integration respects coming_soon chapters and skips hidden stages',
      () {
        final svc = ConquestCampaignService.instance;
        CmsCacheService.instance.setSnapshotForTesting(
          CmsCacheSnapshot(
            cmsVersion: 10,
            quizCategories: {
              'campaign_ch2': DynamicQuizCategoryData(
                id: 'campaign_ch2',
                name: 'الشام والعراق',
                availabilityStatus: 'coming_soon',
                comingSoonMessage: 'قريباً ⏳ — فصل الشام والعراق قيد الإعداد',
              ),
              'campaign_ch1': DynamicQuizCategoryData(
                id: 'campaign_ch1',
                name: 'الحجاز',
                levelOverrides: const {
                  2: LevelOverrideConfig(status: CategoryAvailabilityStatus.hidden),
                },
              ),
            },
          ),
        );

        expect(
          svc.getChapterAvailability(2),
          CategoryAvailabilityStatus.comingSoon,
        );
        expect(svc.isStageComingSoon(2, 1), isTrue);
        expect(svc.isStageHidden(1, 2), isTrue);
      },
    );
  });

  group('M28 Plan 13 v2 — Widget, Boss 3 Shields & RTL 360x800dp Verification', () {
    testWidgets(
      'ConquestMapScreen renders 360x800dp RTL Edge-to-Edge with Canvas fallback, opens Micro-Lore & expands full story',
      (tester) async {
        _configureAndroid15PortraitViewport(tester);

        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(
              size: Size(360, 800),
              disableAnimations: true,
            ),
            child: MaterialApp(home: ConquestMapScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('خريطة الفتوحات'), findsOneWidget);
        expect(find.byKey(const ValueKey('conquest_primary_battle_btn')),
            findsOneWidget);

        // Open Micro-Lore sheet from the primary active battle CTA
        await tester.tap(
          find.byKey(const ValueKey('conquest_primary_battle_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('فجر البعثة ودار الأرقم'), findsOneWidget);
        expect(find.text('اقرأ القصة كاملة 📖'), findsOneWidget);

        // Expand full story
        await tester.tap(
          find.byKey(const ValueKey('conquest_expand_story_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('إخفاء التفاصيل ▲'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Boss Stage 5 enforces «3 دروع صمود», shows 1-line Quick Correction Card on 3rd break, and resets cleanly via «أعد الكرّة ⚔️»',
      (tester) async {
        _configureAndroid15PortraitViewport(tester);

        final bossStage = ConquestChaptersCatalog.stageById(1, 5)!;
        final mockQuestions = List.generate(
          5,
          (i) => Question(
            id: 'boss_q_$i',
            categoryId: 'campaign_ch1',
            levelNumber: 5,
            questionText: 'سؤال بدر الاختباري رقم ${i + 1}',
            options: const ['إجابة صحيحة', 'خطأ أ', 'خطأ ب', 'خطأ ج'],
            correctAnswerIndex: 0,
            explanation: 'تصحيح تاريخي مختصر للسؤال رقم ${i + 1}.',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ConquestBattleScreen(
              stage: bossStage,
              questionsOverride: mockQuestions,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('boss_shields_hud')), findsOneWidget);

        // Wrong answer #1 (2 shields left) -> Quick Correction Card + Next
        await tester.tap(find.byKey(const ValueKey('battle_option_1')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('in_battle_quick_correction_card')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('battle_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Wrong answer #2 (1 shield left) -> Next
        await tester.tap(find.byKey(const ValueKey('battle_option_1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('battle_next_question_btn')),
        );
        await tester.pumpAndSettle();

        // Wrong answer #3 (0 shields left) -> Immediate defeat + Quick Correction Card + Retry!
        await tester.tap(find.byKey(const ValueKey('battle_option_1')));
        await tester.pumpAndSettle();

        expect(find.text('انكسرت دروع الصمود الثلاثة!'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('conquest_quick_correction_card')),
          findsOneWidget,
        );
        expect(find.text('تصحيح تاريخي مختصر للسؤال رقم 3.'), findsOneWidget);
        expect(find.byKey(const ValueKey('conquest_retry_btn')), findsOneWidget);

        // Tap instant «أعد الكرّة ⚔️» and verify battle resets cleanly to Q1
        await tester.tap(find.byKey(const ValueKey('conquest_retry_btn')));
        await tester.pumpAndSettle();
        expect(find.text('سؤال بدر الاختباري رقم 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('M28 Plan 13 v2 — Asset Budget, Pubspec & Historical Bank Audit', () {
    test('assets/images/conquest/ total < 2 MB and assets_raw/ excluded from pubspec.yaml', () {
      final conquestDir = Directory('assets/images/conquest');
      expect(conquestDir.existsSync(), isTrue);

      final files = conquestDir.listSync().whereType<File>().toList();
      expect(files.length, greaterThanOrEqualTo(5));

      var totalBytes = 0;
      for (final f in files) {
        totalBytes += f.lengthSync();
      }
      expect(totalBytes, lessThan(2 * 1024 * 1024));

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('assets_raw'), isFalse);
      expect(pubspec.contains('version: 1.2.1+23'), isTrue);
      expect(pubspec.contains('assets/shaders/fog_of_war.frag'), isTrue);
      expect(pubspec.contains('assets/shaders/water_shimmer.frag'), isTrue);
      expect(pubspec.contains('assets/shaders/day_night_grade.frag'), isTrue);
    });

    test('campaign_ch1.json contains >= 60 unique verified questions across stages 1..10 with explanations', () {
      final bankFile = File('assets/questions/campaign_ch1.json');
      expect(bankFile.existsSync(), isTrue);

      final json = jsonDecode(bankFile.readAsStringSync()) as Map<String, dynamic>;
      final levels = json['levels'] as Map<String, dynamic>;
      expect(levels.keys.length, 10);

      final seenIds = <String>{};
      final seenTexts = <String>{};
      var totalCount = 0;

      for (var lv = 1; lv <= 10; lv++) {
        final list = levels['$lv'] as List<dynamic>;
        final expectedMin = (lv == 5 || lv == 10) ? 8 : 6;
        expect(list.length, greaterThanOrEqualTo(expectedMin));
        for (final raw in list) {
          final q = raw as Map<String, dynamic>;
          final id = (q['id'] ?? '').toString().trim();
          final text = (q['question'] ?? '').toString().trim();
          final options = (q['options'] as List).cast<String>();
          final correct = q['correct'] as int;
          final explanation = (q['explanation'] ?? '').toString().trim();

          expect(id, isNotEmpty);
          expect(seenIds.add(id), isTrue, reason: 'Duplicate question id: $id');
          expect(text, isNotEmpty);
          expect(seenTexts.add(text), isTrue, reason: 'Duplicate question text: $text');
          expect(options.length, 4);
          expect(correct, inInclusiveRange(0, 3));
          expect(explanation, isNotEmpty, reason: 'Missing explanation for $id');
          totalCount++;
        }
      }

      expect(totalCount, greaterThanOrEqualTo(60));
    });
  });
}
