import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ahfad_alsahaba/core/size_config.dart';
import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/cms_models.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_chapters_catalog.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_models.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/models/question_model.dart';
import 'package:ahfad_alsahaba/data/models/store_item_model.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/cloud_sync_service.dart';
import 'package:ahfad_alsahaba/data/services/cms_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/conquest/conquest_campaign_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/data/services/store_service.dart';
import 'package:ahfad_alsahaba/logic/game_controller.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_battle_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_map_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_shader_controller.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/widgets/conquest_battle_result_sheet.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/widgets/conquest_map_viewport.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/widgets/conquest_micro_lore_sheet.dart';
import 'package:ahfad_alsahaba/ui/screens/home/widgets/home_start_button.dart';
import 'package:ahfad_alsahaba/ui/widgets/avatar_frame/royal_frame_style.dart';
import 'package:ahfad_alsahaba/ui/widgets/royal_coin_icon.dart';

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
          contains('frame_conquest_ch1'),
        );
        expect(
          svc.progress.unlockedTitles,
          containsAll(['title_conquest_ch1_b5', 'title_conquest_ch1_b10']),
        );
        expect(
          svc.progress.unlockedScrolls,
          containsAll(['scroll_conquest_ch1_b5', 'scroll_conquest_ch1_b10']),
        );
        expect(
          ProfileService.instance.activeProfile!.unlockedItemIds,
          contains('frame_conquest_ch1'),
        );

        // Merge with an older cloud snapshot having canonical chX_sY keys & chest_ch1_s7
        final olderCloud = ConquestProgress(
          highestChapterUnlocked: 1,
          stageStars: const {'ch1_s1': 1, 'ch2_s1': 2},
          stageBestScores: const {'ch1_s1': 100, 'ch2_s1': 800},
          claimedChests: const {'chest_ch1_s7'},
          unlockedTitles: const {'title_conquest_ch2_b5'},
        );
        await svc.mergeCloudSnapshot(olderCloud);
        expect(svc.progress.starsForStage(1, 1), 3); // GREATEST kept 3!
        expect(svc.progress.starsForStage(2, 1), 2); // Merged from cloud!
        expect(svc.progress.isChestClaimed(1, 7), isTrue); // Set Union!
        expect(
          svc.progress.unlockedTitles,
          containsAll(['title_conquest_ch1_b5', 'title_conquest_ch2_b5']),
        );
        expect(
          ProfileService.instance.activeProfile!.unlockedItemIds,
          contains('title_conquest_ch2_b5'),
        );
      },
    );

    test(
      'Zero Double-Credit reconciliation with 025b RPCs & cross-device syncFromCloud()',
      () async {
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;
        expect(profile.coins, 100);

        // Step 1: Offline/queued stage 1 clear (+75) + stage 4 clear (+100) + chest 4 (+250)
        // Total provisional conquest coins = 425 -> local profile.coins = 525
        var serverUserCoins = 100; // CloudSync holds back pendingUnreconciledCoins!
        final serverStars = <String, int>{};
        var stageRpcCalls = 0;
        svc.rpcInvokerOverride = (fn, params) async {
          if (fn == 'record_conquest_stage_result') {
            stageRpcCalls++;
            final ch = params['p_chapter_id'] as int;
            final st = params['p_stage_number'] as int;
            final stars = params['p_stars'] as int;
            final key = ConquestStage.canonicalStageKey(ch, st);
            final prev = serverStars[key] ?? 0;
            final delta = ConquestCampaignService.computeStageCoins(
              isBoss: st == 5 || st == 10,
              prevStars: prev,
              newStars: stars,
            );
            if (stars > prev) serverStars[key] = stars;
            serverUserCoins += delta;
            return {'ok': true, 'coins_awarded': delta, 'new_coins': serverUserCoins};
          }
          if (fn == 'claim_conquest_chest') {
            serverUserCoins += 250;
            return {'ok': true, 'coins_awarded': 250, 'new_coins': serverUserCoins};
          }
          if (fn == 'get_conquest_progress') {
            return {
              'highest_chapter_unlocked': 2,
              'stage_stars': {'ch2_s5': 3},
              'stage_best_scores': {'ch2_s5': 1200},
              'claimed_chests': ['chest_ch1_s4'],
              'unlocked_titles': ['title_conquest_ch2_b5'],
              'unlocked_frames': ['frame_conquest_ch2'],
              'unlocked_scrolls': ['scroll_conquest_ch2_b5'],
            };
          }
          return {'ok': true};
        };

        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 5,
          totalQuestions: 6,
          score: 50,
        );
        await svc.flushPendingSync();
        expect(svc.pendingUnreconciledCoins, 0);
        expect(profile.coins, 175); // EXACT 100 + 75 (zero double-credit!)

        // Repeat same stage with same score => 0 stage coins, 0 addScore coins, 0 wasted RPCs!
        final callsBeforeReplay = stageRpcCalls;
        final replay = await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 5,
          totalQuestions: 6,
          score: 50,
        );
        await svc.flushPendingSync();
        expect(replay.coinsAwarded, 0);
        expect(replay.scoreAdded, 0);
        expect(stageRpcCalls, callsBeforeReplay);
        expect(profile.coins, 175);

        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 4,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        await svc.flushPendingSync();
        // 175 + 100 (stage 4 3★) + 150 (Level 3 promotion reward from crossing 603 XP!) = 425
        // Proves _executeFlush NEVER wipes local level-up coins while reconciling 025b!
        expect(profile.coins, 425);

        await svc.claimChest(1, 4);
        await svc.flushPendingSync();
        expect(svc.pendingUnreconciledCoins, 0);
        expect(profile.coins, 675); // EXACT 425 + 250 (zero double-credit & zero level-up coin loss!)

        // Cross-device pull via get_conquest_progress() merges rewards without changing coins
        final pulled = await svc.syncFromCloud();
        expect(pulled, isTrue);
        expect(profile.coins, 675);
        expect(svc.progress.starsForStage(2, 5), 3);
        expect(profile.unlockedItemIds, contains('title_conquest_ch2_b5'));
        expect(profile.unlockedItemIds, contains('frame_conquest_ch2'));
        expect(svc.progress.unlockedScrolls, contains('scroll_conquest_ch2_b5'));
      },
    );

    test(
      'Knights Store integrates & equips Conquest Titles/Frames exclusively via victory (no coin purchase)',
      () async {
        StoreService.instance.resetForTesting();
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;

        // Existing classic store catalog & RoyalFrameStyle.styles remain exact (20 & 10)
        expect(StoreItemModel.defaultCatalog.length, 20);
        expect(RoyalFrameStyle.styles.length, 10);

        final badrTitleItem = StoreService.instance.catalog.firstWhere(
          (i) => i.id == 'title_conquest_ch1_b5',
        );
        final hijazFrameItem = StoreService.instance.catalog.firstWhere(
          (i) => i.id == 'frame_conquest_ch1',
        );

        // Locked before victory -> cannot buy with coins!
        expect(StoreService.instance.isItemOwned(badrTitleItem), isFalse);
        final blocked = await StoreService.instance.purchaseOrEquip(badrTitleItem);
        expect(blocked.success, isFalse);

        // Defeat Boss 5 -> unlocks & equips title in Knights Store!
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 5,
          correctCount: 8,
          totalQuestions: 8,
          score: 80,
        );
        expect(StoreService.instance.isItemOwned(badrTitleItem), isTrue);
        final equippedTitle =
            await StoreService.instance.purchaseOrEquip(badrTitleItem);
        expect(equippedTitle.success, isTrue);
        expect(profile.effectiveTitle, 'فارس يوم الفرقان');

        // Conquest frame resolves custom RoyalFrameStyle
        final frameStyle = RoyalFrameStyle.resolve(frameKey: hijazFrameItem.assetKey);
        expect(frameStyle.frameKey, 'frame_conquest_ch1');
        expect(frameStyle.name, 'إطار راية الحجاز الذهبي');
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

        // Close Micro-Lore sheet & open Historical Conquest Scrolls Reader
        Navigator.of(tester.element(find.text('إخفاء التفاصيل ▲'))).pop();
        await tester.pumpAndSettle();

        await ConquestCampaignService.instance.recordStageResult(
          chapterId: 1,
          stageNumber: 5,
          correctCount: 8,
          totalQuestions: 8,
          score: 80,
        );
        await tester.tap(find.byKey(const ValueKey('conquest_scrolls_btn')));
        await tester.pumpAndSettle();
        expect(find.text('مخطوطات الفتوحات التاريخية'), findsOneWidget);
        expect(find.text('1 / 20'), findsOneWidget);

        // Tap unlocked Badr scroll to read full historical manuscript
        await tester.tap(
          find.byKey(const ValueKey('conquest_scroll_scroll_conquest_ch1_b5')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('الحباب بن المنذر'), findsOneWidget);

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
    test(
      'Zero Data Loss: migrateAndSyncForProfile preserves offline guest conquest progress across Google sign-in ID change',
      () async {
        final svc = ConquestCampaignService.instance;
        final guestId = ProfileService.instance.activeProfile!.id;

        // Guest clears Stage 1 & Boss 5 offline before signing in
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 600,
        );
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 5,
          correctCount: 8,
          totalQuestions: 8,
          score: 1200,
        );
        expect(svc.progress.starsForStage(1, 1), 3);
        expect(svc.progress.unlockedTitles, contains('title_conquest_ch1_b5'));

        // Simulate signing in with Google -> activeProfile switches to a different cloud ID
        const cloudProfileId = 'cloud_google_profile_999';
        await svc.migrateAndSyncForProfile(
          previousProfileId: guestId,
          targetProfileId: cloudProfileId,
          syncWithCloud: false,
        );

        // Reload cleanly for cloudProfileId -> zero data loss!
        svc.resetForTesting();
        final cloudProfile = PlayerProfile(
          id: cloudProfileId,
          name: 'فارس السحابة',
          linkedUserId: 'uid-google-999',
        );
        await SharedPrefsService.saveProfilesJson(
          PlayerProfile.profilesToJson([cloudProfile]),
        );
        await SharedPrefsService.setActiveProfileId(cloudProfileId);
        await ProfileService.instance.init();
        await svc.init(forceReload: true);

        expect(svc.progress.starsForStage(1, 1), 3);
        expect(svc.progress.starsForStage(1, 5), 3);
        expect(svc.progress.unlockedTitles, contains('title_conquest_ch1_b5'));
        expect(svc.progress.unlockedScrolls, contains('scroll_conquest_ch1_b5'));
        expect(svc.progress.pendingStageEvents.length, 2);
      },
    );

    test('assets/images/conquest/ includes all 4 bespoke biomes (zero temporary tint), total < 2 MB, and assets_raw/ excluded', () {
      final conquestDir = Directory('assets/images/conquest');
      expect(conquestDir.existsSync(), isTrue);
      expect(File('assets/images/conquest/ch1_hijaz_biome.webp').existsSync(), isTrue);
      expect(File('assets/images/conquest/ch2_levant_iraq_biome.webp').existsSync(), isTrue);
      expect(File('assets/images/conquest/ch3_egypt_maghreb_biome.webp').existsSync(), isTrue);
      expect(File('assets/images/conquest/ch4_andalus_biome.webp').existsSync(), isTrue);

      for (final ch in ConquestChaptersCatalog.chapters) {
        expect(ch.biomeTintColor, isNull,
            reason: 'Chapter ${ch.id} should use bespoke biome art without temporary tint');
        expect(File(ch.biomeAssetPath).existsSync(), isTrue);
      }

      final files = conquestDir.listSync().whereType<File>().toList();
      expect(files.length, greaterThanOrEqualTo(8));

      var totalBytes = 0;
      for (final f in files) {
        totalBytes += f.lengthSync();
      }
      expect(totalBytes, lessThan(2 * 1024 * 1024));

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('assets_raw'), isFalse);
      expect(pubspec.contains('version: 1.5.1+30'), isTrue);
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle.contains('versionCode = 30'), isTrue);
      expect(gradle.contains('versionName = "1.5.1"'), isTrue);
      expect(pubspec.contains('assets/shaders/fog_of_war.frag'), isTrue);
      expect(pubspec.contains('assets/shaders/water_shimmer.frag'), isTrue);
      expect(pubspec.contains('assets/shaders/day_night_grade.frag'), isTrue);
    });

    test('All 4 campaign chapter banks (ch1..ch4) contain 256 unique verified questions across 40 stages', () {
      final seenIds = <String>{};
      final seenTexts = <String>{};
      var totalCount = 0;

      for (var ch = 1; ch <= 4; ch++) {
        final bankFile = File('assets/questions/campaign_ch$ch.json');
        expect(bankFile.existsSync(), isTrue, reason: 'Missing campaign_ch$ch.json');

        final json =
            jsonDecode(bankFile.readAsStringSync()) as Map<String, dynamic>;
        final levels = json['levels'] as Map<String, dynamic>;
        expect(levels.keys.length, 10);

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
            expect(options.toSet().length, 4, reason: 'Duplicate options in $id');
            expect(correct, inInclusiveRange(0, 3));
            expect(explanation, isNotEmpty, reason: 'Missing explanation for $id');
            totalCount++;
          }
        }
      }

      expect(totalCount, 256);
    });

    test(
      'Deterministic flush-then-profileSync order, waitForInFlightFlush, and immediate halt on transient network error',
      () async {
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;
        final callOrder = <String>[];
        final stageGate = Completer<void>();
        final stageProfileSynced = Completer<void>();
        final chestProfileSynced = Completer<void>();

        var serverCoins = profile.coins;
        svc.rpcInvokerOverride = (fn, params) async {
          callOrder.add('rpc_start:$fn');
          if (fn == 'record_conquest_stage_result') {
            await stageGate.future;
            serverCoins += 100;
          } else if (fn == 'claim_conquest_chest') {
            serverCoins += 250;
          }
          callOrder.add('rpc_done:$fn');
          return {'ok': true, 'new_coins': serverCoins};
        };
        svc.profileSyncInvokerOverride = ({bool syncInventory = true}) async {
          callOrder.add('profile_sync:$syncInventory');
          if (!stageProfileSynced.isCompleted) {
            stageProfileSynced.complete();
          } else if (!chestProfileSynced.isCompleted) {
            chestProfileSynced.complete();
          }
        };

        // 1. Trigger stage 4 clear (3★ => +100 coins): flush starts asynchronously
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 4,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );

        // Concurrent external CloudSyncService.computeSyncSafeCoins MUST wait
        // for the in-flight 025b flush before reading pendingUnreconciledCoins!
        final safeCoinsFuture = CloudSyncService.computeSyncSafeCoins(profile);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(callOrder, ['rpc_start:record_conquest_stage_result']);

        stageGate.complete();
        await stageProfileSynced.future;
        final safeCoins = await safeCoinsFuture;

        expect(callOrder, [
          'rpc_start:record_conquest_stage_result',
          'rpc_done:record_conquest_stage_result',
          'profile_sync:false',
        ]);
        expect(svc.pendingUnreconciledCoins, 0);
        expect(safeCoins, 200); // Exact 100 + 100 reconciled!

        // 2. Claim chest 4 (+250): must ALSO run claim_conquest_chest BEFORE profileSync!
        callOrder.clear();
        await svc.claimChest(1, 4);
        await chestProfileSynced.future;
        expect(callOrder, [
          'rpc_start:claim_conquest_chest',
          'rpc_done:claim_conquest_chest',
          'profile_sync:false',
        ]);
        expect(profile.coins, 450);

        // 3. Transient network error on first queued stage MUST halt the loop immediately
        //    so stage 2 is NOT dispatched out-of-order and both stay queued in FIFO order!
        svc.rpcInvokerOverride = null;
        svc.profileSyncInvokerOverride = null;
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 2,
          correctCount: 6,
          totalQuestions: 6,
          score: 60,
        );
        expect(svc.progress.pendingStageEvents.length, 2);

        final attemptedStages = <int>[];
        svc.rpcInvokerOverride = (fn, params) async {
          attemptedStages.add(params['p_stage_number'] as int);
          throw TimeoutException('Simulated transient network drop');
        };
        await svc.flushPendingSync();

        expect(attemptedStages, [1]); // Halted immediately — stage 2 NOT sent!
        expect(svc.cloudRpcUnavailable, isFalse); // Transient error != PGRST202
        expect(
          svc.progress.pendingStageEvents.map((e) => e.stageNumber).toList(),
          [1, 2],
        );
      },
    );

    test(
      'GameController.initializeCategories() strictly excludes campaign_* CMS categories from classic CategoriesScreen',
      () {
        CmsCacheService.instance.setSnapshotForTesting(
          CmsCacheSnapshot(
            cmsVersion: 15,
            quizCategories: {
              'campaign_ch1': const DynamicQuizCategoryData(
                id: 'campaign_ch1',
                name: 'الحجاز وبدايات الفتح',
                isVisible: true,
                availabilityStatus: 'open',
              ),
              'campaign_ch2': const DynamicQuizCategoryData(
                id: 'campaign_ch2',
                name: 'الشام والعراق',
                isVisible: true,
                availabilityStatus: 'open',
              ),
              'custom_companion_history': const DynamicQuizCategoryData(
                id: 'custom_companion_history',
                name: 'مآثر الصحابة',
                isVisible: true,
                availabilityStatus: 'open',
                sortOrder: 70,
              ),
            },
          ),
        );

        final controller = GameController();
        controller.initializeCategories();

        final ids = controller.categories.map((c) => c.id).toList();
        expect(ids.any((id) => id.startsWith('campaign_')), isFalse);
        expect(ids, contains('quran'));
        expect(ids, contains('custom_companion_history'));
      },
    );

    test(
      '025a store_items Conquest rows stay invisible/unowned on legacy clients while remaining conquest-exclusive on new client',
      () {
        final cloudRow = <String, dynamic>{
          'id': 'frame_conquest_ch1',
          'title': 'إطار راية الحجاز الذهبي',
          'description': 'يُفتح بإكمال 30/30 نجمة في الفصل الأول (الحجاز)',
          'category': 'frame',
          'price_coins': 999999,
          'price_gems': 0,
          'min_level': 999,
          'asset_key': 'frame_conquest_ch1',
          'is_visible': false,
          'sort_order': 140,
          'metadata': {
            'source': 'conquest_campaign',
            'unlockHint': 'اجمع 30/30 نجمة في الفصل الأول على خريطة الفتوحات',
          },
        };

        // Simulated legacy 1.2.1 parse (no conquestRewardsCatalog fallback):
        final legacyParsed = StoreItemModel.fromCloudJson(cloudRow);
        expect(legacyParsed.isVisible, isFalse);
        expect(legacyParsed.isDefaultFree, isFalse);
        expect(legacyParsed.minLevel, 999);
        expect(legacyParsed.priceCoins, 999999);

        // New Conquest-capable client merge via CmsCacheService + StoreService:
        CmsCacheService.instance.setSnapshotForTesting(
          CmsCacheSnapshot(
            cmsVersion: 16,
            storeItems: {'frame_conquest_ch1': legacyParsed},
          ),
        );
        StoreService.instance.resetForTesting();

        final frames = StoreService.instance.itemsByCategory(StoreItemCategory.frame);
        expect(frames.length, 20); // 10 classic + 10 Conquest frames
        final mergedFrame = frames.firstWhere((f) => f.id == 'frame_conquest_ch1');
        expect(mergedFrame.isConquestExclusive, isTrue);
        expect(mergedFrame.isVisible, isTrue);
        expect(mergedFrame.priceCoins, 0);
        expect(StoreService.instance.isItemOwned(mergedFrame), isFalse);
      },
    );

    testWidgets(
      'ConquestBattleScreen back-press during 850ms final-question delay saves outcome exactly once before popping',
      (WidgetTester tester) async {
        _configureAndroid15PortraitViewport(tester);
        final stage1 = ConquestChaptersCatalog.stageById(1, 1)!;
        final questions = List.generate(
          2,
          (i) => Question(
            id: 'q_exit_$i',
            categoryId: 'campaign_ch1',
            levelNumber: 1,
            questionText: 'سؤال اختبار الرجوع السريع رقم ${i + 1}؟',
            options: const ['الإجابة الصحيحة', 'خطأ أ', 'خطأ ب', 'خطأ ج'],
            correctAnswerIndex: 0,
            explanation: 'توضيح تاريخي مختصر',
          ),
        );

        ConquestStageOutcome? poppedOutcome;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const ValueKey('open_battle_btn'),
                    onPressed: () async {
                      poppedOutcome = await Navigator.of(context)
                          .push<ConquestStageOutcome>(
                        MaterialPageRoute(
                          builder: (_) => ConquestBattleScreen(
                            stage: stage1,
                            questionsOverride: questions,
                          ),
                        ),
                      );
                    },
                    child: const Text('Start'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('open_battle_btn')));
        await tester.pumpAndSettle();

        // Answer Question 1 correctly & let 850ms timer advance to Question 2
        await tester.tap(find.byKey(const ValueKey('battle_option_0')));
        await tester.pump(const Duration(milliseconds: 950));

        // Answer Question 2 (FINAL question) correctly -> starts 850ms auto-finish timer
        await tester.tap(find.byKey(const ValueKey('battle_option_0')));
        await tester.pump(const Duration(milliseconds: 100));

        // Immediately press back BEFORE the 850ms timer completes!
        await tester.tap(find.byKey(const ValueKey('battle_back_btn')));
        await tester.pumpAndSettle();

        // Outcome MUST be saved & returned (not lost!), recorded exactly ONCE!
        expect(poppedOutcome, isNotNull);
        expect(poppedOutcome!.passed, isTrue);
        expect(poppedOutcome!.starsEarned, 3);
        expect(ConquestCampaignService.instance.progress.starsForStage(1, 1), 3);
        expect(
          ConquestCampaignService.instance.progress.pendingStageEvents.length,
          1,
        );
      },
    );

    test(
      'All 40 Conquest stages stay on 9:16 caravan roads with zero Stage 9/10 clamp collision',
      () {
        const h = ConquestMapViewport.chapterHeight;
        expect(h, inInclusiveRange(820.0, 860.0));

        for (final chapter in ConquestChaptersCatalog.chapters) {
          expect(chapter.stages.length, 10);
          double? prevTop;
          for (final stage in chapter.stages) {
            expect(
              stage.y,
              inInclusiveRange(0.17, 0.91),
              reason: 'Ch${chapter.id} S${stage.stageNumber} y out of [0.17..0.91]',
            );
            final rawTop = stage.y * h - (stage.isBoss ? 59.0 : 51.0);
            final clampedTop = rawTop.clamp(108.0, h - 108.0);
            if (stage.stageNumber == 10) {
              expect(
                rawTop,
                greaterThanOrEqualTo(108.0),
                reason:
                    'Ch${chapter.id} Boss Stage 10 ($rawTop) must clear 3-line locked chapter banner (>= 108.0)',
              );
            }
            if (prevTop != null) {
              final verticalGap = prevTop - clampedTop;
              expect(
                verticalGap,
                greaterThanOrEqualTo(stage.stageNumber == 10 ? 70.0 : 60.0),
                reason:
                    'Ch${chapter.id} S${stage.stageNumber - 1}->S${stage.stageNumber} vertical separation too tight ($verticalGap dp)',
              );
            }
            prevTop = clampedTop;
          }
        }
      },
    );

    testWidgets(
      'ConquestMapScreen HUD displays RoyalCoinIcon and zero legacy dollar icons',
      (WidgetTester tester) async {
        _configureAndroid15PortraitViewport(tester);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ConquestMapScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(RoyalCoinIcon), findsWidgets);
        expect(find.byIcon(Icons.monetization_on_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HomeStartButton Pyramid 1+2 renders zero-overflow on 360x800dp RTL and respects onlineAllowed guard',
      (WidgetTester tester) async {
        _configureAndroid15PortraitViewport(tester);
        final prevFlags = AppControlService.instance.featureFlagsNotifier.value;
        addTearDown(() {
          AppControlService.instance.featureFlagsNotifier.value = prevFlags;
        });

        var startTapped = false;
        var mapTapped = false;
        var onlineTapped = false;

        AppControlService.instance.featureFlagsNotifier.value =
            const AppFeatureFlags(onlineMultiplayer: true);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.emeraldBanner),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Builder(
                builder: (context) {
                  SizeConfig().init(context);
                  return Scaffold(
                    body: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: HomeStartButton(
                          onTap: () => startTapped = true,
                          onConquestMapTap: () => mapTapped = true,
                          onOnlineBattleTap: () => onlineTapped = true,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byKey(const ValueKey('home_start_challenge_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_conquest_map_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_online_battle_btn')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_online_live_dot')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('home_start_challenge_btn')));
        await tester.tap(find.byKey(const ValueKey('home_conquest_map_btn')));
        await tester.tap(find.byKey(const ValueKey('home_online_battle_btn')));
        expect(startTapped, isTrue);
        expect(mapTapped, isTrue);
        expect(onlineTapped, isTrue);

        // Disable onlineMultiplayer flag -> live dot hides & callback is blocked!
        onlineTapped = false;
        AppControlService.instance.featureFlagsNotifier.value =
            const AppFeatureFlags(onlineMultiplayer: false);
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.byKey(const ValueKey('home_online_live_dot')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('home_online_battle_btn')));
        await tester.pump(const Duration(milliseconds: 150));
        expect(onlineTapped, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'Forensic #1: _executeFlush preserves unsynced offline classic coins AND prevents double-credit',
      () async {
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;
        // Cloud has 300 coins; player earned +200 offline classic coins -> local 500
        profile.coins = 500;
        await ProfileService.instance.saveActiveProfile();

        // Intercept RPC so we control flush explicitly
        svc.rpcInvokerOverride = (fn, params) async {
          if (fn == 'record_conquest_stage_result') {
            // Server adds +100 to cloud 300 -> new_coins = 400 (doesn't know about offline +200 yet)
            return {'ok': true, 'coins_awarded': 100, 'new_coins': 400};
          }
          return {'ok': true};
        };
        svc.profileSyncInvokerOverride = ({bool syncInventory = true}) async {};

        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 20,
        );
        await svc.waitForInFlightFlush();

        // Offline +200 classic coins MUST NOT be wiped! (500 + 100 = 600, NOT 400!)
        expect(ProfileService.instance.activeProfile!.coins, 600);
        expect(svc.progress.pendingStageEvents, isEmpty);

        // Now test Device B duplicate replay where server awards 0 (already cleared on Device A)
        profile.coins = 300;
        await ProfileService.instance.saveActiveProfile();
        svc.rpcInvokerOverride = (fn, params) async {
          if (fn == 'record_conquest_stage_result') {
            return {'ok': true, 'coins_awarded': 0, 'new_coins': 400};
          }
          return {'ok': true};
        };
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 2,
          correctCount: 6,
          totalQuestions: 6,
          score: 20,
        );
        await svc.waitForInFlightFlush();
        // Server floor (400) adopted cleanly, local +100 delta reversed (300+100-100=300 < 400 -> 400)
        expect(ProfileService.instance.activeProfile!.coins, 400);
      },
    );

    test(
      'Forensic #2: P0001 permanent rejection drops poison event & reverses provisional coins while transient network error halts FIFO',
      () async {
        final svc = ConquestCampaignService.instance;
        final profile = ProfileService.instance.activeProfile!;
        profile.coins = 200;
        await ProfileService.instance.saveActiveProfile();

        // Queue two events offline first (null invoker / network error)
        svc.rpcInvokerOverride = (fn, params) async {
          throw Exception('SocketException: offline');
        };
        svc.profileSyncInvokerOverride = ({bool syncInventory = true}) async {};

        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 20,
        );
        await svc.waitForInFlightFlush();
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 2,
          correctCount: 6,
          totalQuestions: 6,
          score: 20,
        );
        await svc.waitForInFlightFlush();
        expect(svc.progress.pendingStageEvents.length, 2);
        expect(profile.coins, 400); // 200 + 100 + 100

        // Event 1 permanently rejected with PostgreSQL P0001, Event 2 succeeds!
        final calledStages = <int>[];
        var resyncRequested = false;
        svc.rpcInvokerOverride = (fn, params) async {
          if (fn == 'get_conquest_progress') {
            resyncRequested = true;
            return {'highest_chapter_unlocked': 1, 'stage_stars': <String, int>{}};
          }
          final st = params['p_stage_number'] as int;
          calledStages.add(st);
          if (st == 1) {
            throw const PostgrestException(
              message: 'Invalid score: 99999',
              code: 'P0001',
            );
          }
          return {'ok': true, 'coins_awarded': 100, 'new_coins': 300};
        };

        await svc.flushPendingSync();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Poison event dropped (no deadlock!), event 2 synced, poison provisional 100 reversed -> 300!
        expect(calledStages, equals([1, 2]));
        expect(svc.progress.pendingStageEvents, isEmpty);
        expect(profile.coins, 300);
        expect(resyncRequested, isTrue);

        // Auth required P0001 must NOT be treated as permanent rejection
        expect(
          ConquestCampaignService.isPermanentRejectionError(
            const PostgrestException(
              message: 'Authentication required',
              code: 'P0001',
            ),
          ),
          isFalse,
        );
      },
    );

    test(
      'Forensic #3: Account lifecycle — migrateAndSyncForProfile cleans source keys, clearLocalState resets RAM & disk, deleteCloudProgress invokes 025b RPC',
      () async {
        final svc = ConquestCampaignService.instance;
        final guestId = ProfileService.instance.activeProfile!.id;
        await svc.recordStageResult(
          chapterId: 1,
          stageNumber: 1,
          correctCount: 6,
          totalQuestions: 6,
          score: 600,
        );
        expect(svc.progress.starsForStage(1, 1), 3);

        // Migrate to cloud profile -> source guest key must be deleted!
        const cloudId = 'cloud_account_A';
        await svc.migrateAndSyncForProfile(
          previousProfileId: guestId,
          targetProfileId: cloudId,
          syncWithCloud: false,
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('conquest_campaign_progress_v1_$guestId'), isNull);
        expect(prefs.getString('conquest_campaign_progress_v1_guest'), isNull);
        expect(prefs.getString('conquest_campaign_progress_v1_$cloudId'), isNotNull);

        // Cloud deletion calls `delete_own_conquest_progress`
        var deletedRpcCalled = false;
        svc.rpcInvokerOverride = (fn, params) async {
          if (fn == 'delete_own_conquest_progress') {
            deletedRpcCalled = true;
            return {'ok': true, 'deleted_rows': 1};
          }
          return {'ok': true};
        };
        expect(await svc.deleteCloudProgress(), isTrue);
        expect(deletedRpcCalled, isTrue);

        // clearLocalState wipes RAM + disk immediately
        await svc.clearLocalState(removeAllStoredKeys: true);
        expect(svc.progress.totalStars, 0);
        expect(prefs.getString('conquest_campaign_progress_v1_$cloudId'), isNull);
      },
    );

    testWidgets(
      'Forensic #4: 1★->2★ replay shows accurate +30 upgrade messaging (never falsely claims 3★ completed) & uses RoyalCoinIcon',
      (WidgetTester tester) async {
        _configureAndroid15PortraitViewport(tester);
        final stage1 = ConquestChaptersCatalog.stageById(1, 1)!;

        // 1. Micro-Lore sheet for an already 1★ stage must show '+30 ديناراً عند بلوغ 3★' & RoyalCoinIcon
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
            home: Scaffold(
              body: ConquestMicroLoreSheet(
                stage: stage1,
                earnedStars: 1,
                isUnlocked: true,
                isComingSoon: false,
                isChestClaimed: false,
                onStartBattle: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('+30 ديناراً عند بلوغ 3★'), findsOneWidget);
        expect(find.byType(RoyalCoinIcon), findsOneWidget);

        // 2. Battle result sheet when replaying 1★ -> 2★ (coinsAwarded=0, bestStars=2)
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
            home: Scaffold(
              body: ConquestBattleResultView(
                stage: stage1,
                outcome: const ConquestStageOutcome(
                  chapterId: 1,
                  stageNumber: 1,
                  starsEarned: 2,
                  bestStars: 2,
                  coinsAwarded: 0,
                  scoreAdded: 0,
                  isFirstClear: false,
                  passed: true,
                ),
                correctCount: 5,
                totalQuestions: 6,
                bossShieldsDepleted: false,
                onRetry: () {},
                onReturnToMap: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('+30 ديناراً إضافياً'), findsOneWidget);
        expect(find.textContaining('مكتملة بـ 3 نجوم'), findsNothing);
      },
    );
  });
}
