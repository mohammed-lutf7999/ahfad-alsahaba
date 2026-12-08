import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/arabic_puzzle_normalizer.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_chapters_catalog.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_models.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/models/puzzle_payload_models.dart';
import 'package:ahfad_alsahaba/data/models/store_item_model.dart';
import 'package:ahfad_alsahaba/data/services/conquest/conquest_campaign_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/data/services/store_service.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_map_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_shader_controller.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/grand_islamic_atlas_screen.dart';
import 'package:ahfad_alsahaba/ui/widgets/avatar_frame/royal_frame_style.dart';

void _setPortrait360x800(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    ConquestShaderController.forceFallbackForTesting = true;
    SharedPreferences.setMockInitialValues({
      'sound_enabled': false,
      'vibration_enabled': false,
      'onboarding_seen': true,
      'has_seen_tutorial': true,
    });
    await SharedPrefsService.init(forceReload: true);
    final profile = PlayerProfile(
      id: 'atlas_tester',
      name: 'فارس الأطلس',
      coins: 500,
    );
    await SharedPrefsService.saveProfilesJson(
      PlayerProfile.profilesToJson([profile]),
    );
    await SharedPrefsService.setActiveProfileId(profile.id);
    await ProfileService.instance.init();
    ConquestCampaignService.instance.resetForTesting();
    StoreService.instance.resetForTesting();
  });

  group('M43–M45 Plan 23 — 10-Chapter Grand Islamic Atlas Integrity', () {
    test('Catalog exposes 10 chapters, 100 stages, 300 max stars, 20 scrolls, 10 bespoke WebPs (< 2 MB)', () {
      expect(ConquestChaptersCatalog.maxChapterId, 10);
      expect(ConquestChaptersCatalog.chapters.length, 10);
      expect(ConquestChaptersCatalog.maxTotalStars, 300);
      expect(ConquestChaptersCatalog.totalScrollsCount, 20);

      final seenFrameIds = <String>{};
      final seenTitleIds = <String>{};
      final seenScrollIds = <String>{};

      for (var chIdx = 1; chIdx <= 10; chIdx++) {
        final ch = ConquestChaptersCatalog.chapterById(chIdx);
        expect(ch.id, chIdx);
        expect(ch.categoryId, 'campaign_ch$chIdx');
        expect(ch.stages.length, 10);
        expect(ch.biomeTintColor, isNull);
        expect(File(ch.biomeAssetPath).existsSync(), isTrue,
            reason: 'Missing biome asset for Ch$chIdx: ${ch.biomeAssetPath}');
        expect(ch.atlasShortName.isNotEmpty, isTrue);
        expect(ch.atlasPosition.dx, inInclusiveRange(0.05, 0.95));
        expect(ch.atlasPosition.dy, inInclusiveRange(0.10, 0.90));
        expect(seenFrameIds.add(ch.chapterFrameId), isTrue);

        // Verify procedural RoyalFrameStyle exists for all 10 chapters
        final resolvedStyle = RoyalFrameStyle.resolve(frameKey: ch.chapterFrameId);
        expect(resolvedStyle.frameKey, ch.chapterFrameId);

        for (final s in ch.stages) {
          expect(s.chestCoins,
              s.stageNumber == 4 ? 250 : s.stageNumber == 7 ? 350 : s.stageNumber == 10 ? 500 : 0);
          if (s.isBoss) {
            expect(seenTitleIds.add(s.bossTitleId!), isTrue);
            expect(seenScrollIds.add(s.bossScrollId!), isTrue);
          }
        }
      }

      expect(seenFrameIds.length, 10);
      expect(seenTitleIds.length, 20);
      expect(seenScrollIds.length, 20);
      expect(StoreItemModel.conquestRewardsCatalog.length, 30);

      final conquestDir = Directory('assets/images/conquest');
      final totalBytes = conquestDir
          .listSync()
          .whereType<File>()
          .fold<int>(0, (sum, f) => sum + f.lengthSync());
      expect(totalBytes, lessThan(2 * 1024 * 1024));
    });

    test('All 10 chapter JSON banks (640 challenges) pass full puzzle, crossword & 4-option fallback validation', () {
      final seenIds = <String>{};
      final seenQuestions = <String>{};
      var totalQuestions = 0;
      var totalPuzzles = 0;
      var totalCrosswords = 0;

      for (var ch = 1; ch <= 10; ch++) {
        final file = File('assets/questions/campaign_ch$ch.json');
        expect(file.existsSync(), isTrue, reason: 'Missing campaign_ch$ch.json');
        final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        expect(data['categoryId'], 'campaign_ch$ch');
        final levels = data['levels'] as Map<String, dynamic>;
        expect(levels.length, 10);

        for (var lv = 1; lv <= 10; lv++) {
          final list = levels['$lv'] as List<dynamic>;
          expect(list.length, (lv == 5 || lv == 10) ? 8 : 6,
              reason: 'Unexpected question count at Ch$ch S$lv');

          for (final raw in list) {
            final map = raw as Map<String, dynamic>;
            final id = map['id'] as String;
            expect(seenIds.add(id), isTrue, reason: 'Duplicate ID $id');
            expect(seenQuestions.add((map['question'] as String).trim()), isTrue,
                reason: 'Duplicate question text at $id');
            final options = (map['options'] as List).cast<String>();
            expect(options.length, 4, reason: 'Missing 4 fallback options at $id');
            expect(options.toSet().length, 4, reason: 'Duplicate options at $id');
            final correct = map['correct'] as int;
            expect(correct, inInclusiveRange(0, 3));

            totalQuestions++;
            final qType = (map['questionType'] as String?) ?? 'mcq';
            if (qType != 'mcq') {
              totalPuzzles++;
              final payload = map['puzzlePayload'] as Map<String, dynamic>;
              if (qType == 'word_wheel') {
                final ww = WordWheelPayload.fromJson(payload);
                expect(
                  ArabicPuzzleNormalizer.isWordFormableFromLetters(
                    ww.targetWord,
                    ww.wheelLetters,
                  ),
                  isTrue,
                  reason: 'Unformable word_wheel at $id',
                );
              } else if (qType == 'letter_tiles') {
                final lt = LetterTilesPayload.fromJson(payload);
                expect(
                  ArabicPuzzleNormalizer.isWordFormableFromLetters(
                    lt.targetWord,
                    lt.tiles,
                  ),
                  isTrue,
                  reason: 'Unformable letter_tiles at $id',
                );
              } else if (qType == 'mini_crossword') {
                totalCrosswords++;
                final cw = MiniCrosswordPayload.fromJson(payload);
                final grid = <String, String>{};
                for (final e in cw.entries) {
                  final chars = ArabicPuzzleNormalizer.splitLetters(
                    ArabicPuzzleNormalizer.normalizeForMatch(e.word),
                  );
                  for (var i = 0; i < chars.length; i++) {
                    final r = e.isAcross ? e.row : e.row + i;
                    final c = e.isAcross ? e.col + i : e.col;
                    expect(r, inInclusiveRange(0, cw.rows - 1),
                        reason: 'Row out of bounds at $id');
                    expect(c, inInclusiveRange(0, cw.cols - 1),
                        reason: 'Col out of bounds at $id');
                    final key = '$r,$c';
                    if (grid.containsKey(key)) {
                      expect(grid[key], chars[i],
                          reason: 'Crossword intersection mismatch at $id ($key)');
                    } else {
                      grid[key] = chars[i];
                    }
                  }
                }
              }
            }
          }
        }
      }

      expect(totalQuestions, 640);
      expect(totalPuzzles, greaterThanOrEqualTo(220));
      expect(totalCrosswords, 20);
    });

    test('Legacy v1.5.0 Ch4-completed save automatically unlocks Chapter 5 & progresses all the way to Chapter 10', () async {
      // Simulate existing player who cleared Ch1..Ch4 on v1.5.0 (saved with highest=4)
      final preStars = <String, int>{};
      for (var ch = 1; ch <= 4; ch++) {
        for (var s = 1; s <= 10; s++) {
          preStars['ch${ch}_s$s'] = 2; // 20/30 stars per chapter + Boss 10 >= 1
        }
      }
      final upgraded = ConquestProgress.fromJson({
        'highestChapterUnlocked': 4,
        'stageStars': preStars,
      });
      expect(upgraded.highestChapterUnlocked, 5);

      // Drive real progression from Chapter 5 -> Chapter 10 and earn Ch10 frame + title + chest
      final svc = ConquestCampaignService.instance;
      await svc.mergeCloudSnapshot(upgraded);
      expect(svc.isChapterUnlocked(5), isTrue);
      expect(svc.isChapterUnlocked(6), isFalse);

      for (var ch = 5; ch <= 10; ch++) {
        for (var s = 1; s <= 10; s++) {
          final isBoss = s == 5 || s == 10;
          final outcome = await svc.recordStageResult(
            chapterId: ch,
            stageNumber: s,
            correctCount: isBoss ? 8 : 6,
            totalQuestions: isBoss ? 8 : 6,
            score: 600,
          );
          expect(outcome.passed, isTrue);
          expect(outcome.starsEarned, 3);
        }
        expect(svc.progress.unlockedFrames.contains('frame_conquest_ch$ch'), isTrue);
        expect(svc.progress.unlockedTitles.contains('title_conquest_ch${ch}_b10'), isTrue);
        final chest10 = await svc.claimChest(ch, 10);
        expect(chest10.success, isTrue);
        expect(chest10.coinsAwarded, 500);
      }

      expect(svc.progress.highestChapterUnlocked, 10);
      expect(svc.progress.unlockedScrolls.length, 12); // Ch5..Ch10 Boss 5 & 10 scrolls
      expect(svc.progress.totalStars, (4 * 20) + (6 * 30)); // 80 + 180 = 260
    });
  });

  group('M44 Plan 23 — GrandIslamicAtlasScreen & Virtualized ConquestMapScreen UI (360dp RTL)', () {
    testWidgets('GrandIslamicAtlasScreen renders all 10 regions with zero overflow and returns selected chapter', (tester) async {
      _setPortrait360x800(tester);
      int? returnedChapter;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  returnedChapter = await Navigator.push<int?>(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => const GrandIslamicAtlasScreen(),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('أطلس الفتوحات الإسلامي الكبير'), findsOneWidget);
      expect(find.byKey(const ValueKey('atlas_region_pin_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('atlas_region_pin_10')), findsOneWidget);

      // Scroll horizontal RTL region ribbon until Chapter 6 chip is fully visible
      final chip6 = find.byKey(const ValueKey('atlas_chip_6'));
      await tester.scrollUntilVisible(
        chip6,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(chip6);
      await tester.pump();
      await tester.tap(chip6);
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const ValueKey('atlas_enter_chapter_6')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('atlas_enter_chapter_6')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(returnedChapter, 6);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ConquestMapScreen displays 0/300 stars HUD and Atlas navigation button without overflow', (tester) async {
      _setPortrait360x800(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.getThemeFor(AppCustomTheme.emeraldBanner),
          home: const ConquestMapScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('0/300'), findsOneWidget);
      expect(find.byKey(const ValueKey('conquest_atlas_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
