import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/core/app_routes.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/core/viral_share_helper.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/conquest/conquest_models.dart';
import 'package:ahfad_alsahaba/data/models/quote_model.dart';
import 'package:ahfad_alsahaba/data/models/share_card_data_model.dart';
import 'package:ahfad_alsahaba/data/services/viral_growth_service.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/widgets/conquest_battle_result_sheet.dart';
import 'package:ahfad_alsahaba/ui/widgets/share_action_bottom_sheet.dart';
import 'package:ahfad_alsahaba/ui/widgets/viral_share_card_render_box.dart';

Widget _wrapRtl360(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: const [AppCustomTheme.andalusianGold],
    ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init(forceReload: true);
    ViralShareHelper.shareDispatcherOverride = null;
    ViralGrowthService.instance.resetForTesting();
  });

  tearDown(() {
    ViralShareHelper.shareDispatcherOverride = null;
  });

  group('Plan 12 — ViralShareHelper Safety & Hygiene', () {
    test('resolveSafePixelRatio strictly clamps DPI to [2.0, 2.5]', () {
      expect(ViralShareHelper.resolveSafePixelRatio(1.0), 2.0);
      expect(ViralShareHelper.resolveSafePixelRatio(1.75), 2.0);
      expect(ViralShareHelper.resolveSafePixelRatio(2.25), 2.25);
      expect(ViralShareHelper.resolveSafePixelRatio(3.0), 2.5);
      expect(ViralShareHelper.resolveSafePixelRatio(4.5), 2.5);
      expect(ViralShareHelper.resolveSafePixelRatio(0.0), 2.0);
      expect(ViralShareHelper.resolveSafePixelRatio(-3.0), 2.0);
      expect(ViralShareHelper.resolveSafePixelRatio(double.nan), 2.0);
      expect(ViralShareHelper.resolveSafePixelRatio(double.infinity), 2.0);
    });

    test('cleanupStaleTempCards removes stale temp cards and keeps fresh/other files',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('sahaba_viral_test_');
      try {
        final stale = File('${tempDir.path}/sahaba_viral_card_old.png');
        final fresh = File('${tempDir.path}/sahaba_viral_card_new.png');
        final unrelated = File('${tempDir.path}/other_image.png');
        await stale.writeAsBytes([1, 2, 3]);
        await fresh.writeAsBytes([4, 5, 6]);
        await unrelated.writeAsBytes([7, 8, 9]);
        await stale.setLastModified(
          DateTime.now().subtract(const Duration(hours: 3)),
        );
        await unrelated.setLastModified(
          DateTime.now().subtract(const Duration(hours: 5)),
        );

        final deleted = await ViralShareHelper.cleanupStaleTempCards(
          tempDir,
          maxAge: const Duration(hours: 1),
        );

        expect(deleted, 1);
        expect(await stale.exists(), isFalse);
        expect(await fresh.exists(), isTrue);
        expect(await unrelated.exists(), isTrue);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('Plan 12 — ShareCardData Factories & Deep Link Router', () {
    test('all 6 ShareCardData factories include valid Arabic metadata and Play URL',
        () {
      final quote = Quote(
        id: 'q1',
        title: 'الثبات على الحق',
        author: 'عمر بن الخطاب رضي الله عنه',
        text: 'حاسبوا أنفسكم قبل أن تحاسبوا.',
        reference: 'حلية الأولياء',
      );
      final cards = [
        ShareCardData.soloQuiz(
          categoryName: 'السيرة النبوية',
          levelNumber: 3,
          correctAnswers: 9,
          totalQuestions: 10,
          totalScore: 450,
          stars: 3,
          playerName: 'طارق',
          playerRank: 'فارس المعرفة',
        ),
        ShareCardData.conquestVictory(
          stageTitle: 'فتح مكة المكرمة',
          isBoss: true,
          stars: 3,
          correctCount: 8,
          totalQuestions: 8,
          coinsAwarded: 120,
          playerName: 'خالد',
          playerRank: 'قائد الفتح',
          unlockedTitle: 'سيف الفجر',
        ),
        ShareCardData.onlineMatchWin(
          myScore: 920,
          opponentScore: 760,
          opponentName: 'عبدالله',
          trophyDelta: 25,
          playerName: 'سعد',
          playerRank: 'فارس الميدان',
        ),
        ShareCardData.rankUp(
          newLevel: 12,
          newTitle: 'حامل اللواء',
          coinsAwarded: 80,
          playerName: 'بلال',
          badgeColor: const Color(0xFFF3C644),
        ),
        ShareCardData.dailyQuote(quote),
        ShareCardData.libraryArticle(
          sectionTitle: 'الأذكار',
          title: 'سيد الاستغفار',
          subtitle: 'أذكار الصباح',
          content: List.filled(40, 'اللهم أنت ربي لا إله إلا أنت ').join(),
          sourceRef: 'صحيح البخاري',
        ),
      ];

      expect(cards.map((c) => c.kind).toSet().length, ShareCardKind.values.length);
      for (final card in cards) {
        expect(card.headline.trim(), isNotEmpty);
        expect(card.subtitle.trim(), isNotEmpty);
        expect(card.kind.arabicBadge.trim(), isNotEmpty);
        expect(card.shareCaption, contains(ShareCardData.playStoreUrl));
      }
      // Library excerpt clamped to <= 260 chars + ellipsis for clean card visual
      expect(cards.last.subtitle.length, lessThanOrEqualTo(260));
      expect(cards.last.subtitle.endsWith('…'), isTrue);
    });

    test('resolveRouteForDeepLink routes sahaba:// targets accurately', () {
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://quick-challenge'),
        AppRoutes.dailyChallenge,
      );
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://daily'),
        AppRoutes.dailyChallenge,
      );
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://library'),
        AppRoutes.library,
      );
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://azkar'),
        AppRoutes.library,
      );
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://conquest'),
        AppRoutes.conquestMap,
      );
      expect(
        ViralGrowthService.resolveRouteForDeepLink('sahaba://challenge'),
        AppRoutes.challenge,
      );
      expect(ViralGrowthService.resolveRouteForDeepLink('https://google.com'), isNull);
      expect(ViralGrowthService.resolveRouteForDeepLink('sahaba://unknown'), isNull);
      expect(ViralGrowthService.resolveRouteForDeepLink(''), isNull);
      expect(ViralGrowthService.resolveRouteForDeepLink(null), isNull);

      // Cold-start safety: AppRoutes must never emit "صفحة غير موجودة" for sahaba://
      final deepRoute = AppRoutes.generateRoute(
        const RouteSettings(name: 'sahaba://quick-challenge'),
      );
      expect(deepRoute, isA<PageRouteBuilder>());
    });

    test('syncDailyQuoteToWidget persists quote & pool and local share stats increment',
        () async {
      final q1 = Quote(
        id: 'q1',
        title: 'الصدق',
        author: 'أبو بكر الصديق',
        text: 'الصدق أمانة والكذب خيانة.',
        reference: 'الخطبة الأولى',
      );
      final q2 = Quote(
        id: 'q2',
        title: 'الصبر',
        author: 'علي بن أبي طالب',
        text: 'الصبر من الإيمان بمنزلة الرأس من الجسد.',
        reference: 'حلية الأولياء',
      );

      await ViralGrowthService.instance.syncDailyQuoteToWidget(
        q1,
        pool: [q1, q2],
      );

      expect(SharedPrefsService.getCachedDailyWidgetQuoteText(), q1.text);
      expect(SharedPrefsService.getCachedDailyWidgetQuoteAuthor(), q1.author);

      final c1 = await ViralGrowthService.instance
          .recordLocalShareEvent(ShareCardKind.conquestVictory);
      final c2 = await ViralGrowthService.instance
          .recordLocalShareEvent(ShareCardKind.conquestVictory);
      await ViralGrowthService.instance
          .recordLocalShareEvent(ShareCardKind.dailyQuote);

      expect(c1, 1);
      expect(c2, 2);
      final stats = ViralGrowthService.instance.getLocalShareStats();
      expect(stats[ShareCardKind.conquestVictory.wireKey], 2);
      expect(stats[ShareCardKind.dailyQuote.wireKey], 1);
    });
  });

  group('Plan 12 — RTL 360x800dp Widget & PNG Capture Tests', () {
    testWidgets('ViralShareCardRenderBox renders all 6 kinds with zero overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final quote = Quote(
        id: 'q1',
        title: 'طلب العلم',
        author: 'الإمام الشافعي',
        text: 'العلم صيد والكتابة قيده.',
        reference: 'ديوان الشافعي',
      );
      final cards = [
        ShareCardData.soloQuiz(
          categoryName: 'الفتوحات',
          levelNumber: 2,
          correctAnswers: 8,
          totalQuestions: 10,
          totalScore: 320,
          stars: 2,
          playerName: 'أحمد',
          playerRank: 'مقاتل',
        ),
        ShareCardData.conquestVictory(
          stageTitle: 'غزوة بدر الكبرى',
          isBoss: true,
          stars: 3,
          correctCount: 8,
          totalQuestions: 8,
          coinsAwarded: 150,
          playerName: 'أحمد',
          playerRank: 'قائد',
        ),
        ShareCardData.onlineMatchWin(
          myScore: 800,
          opponentScore: 650,
          opponentName: 'عمر',
          trophyDelta: 20,
          playerName: 'أحمد',
          playerRank: 'قائد',
        ),
        ShareCardData.rankUp(
          newLevel: 5,
          newTitle: 'نجم الفرسان',
          coinsAwarded: 50,
          playerName: 'أحمد',
          badgeColor: const Color(0xFFF3C644),
        ),
        ShareCardData.dailyQuote(quote),
        ShareCardData.libraryArticle(
          sectionTitle: 'الأذكار',
          title: 'أذكار الصباح',
          content: 'أصبحنا وأصبح الملك لله والحمد لله لا شريك له.',
          sourceRef: 'صحيح مسلم',
        ),
      ];

      for (final card in cards) {
        final key = GlobalKey();
        await tester.pumpWidget(
          _wrapRtl360(
            Center(
              child: SingleChildScrollView(
                child: ViralShareCardRenderBox(boundaryKey: key, data: card),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text(card.headline), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'ShareActionBottomSheet captures real PNG bytes via RepaintBoundary and increments stats',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Uint8List? capturedPng;
      String? capturedCaption;
      ViralShareHelper.shareDispatcherOverride = (bytes, caption) async {
        capturedPng = bytes;
        capturedCaption = caption;
      };

      final card = ShareCardData.conquestVictory(
        stageTitle: 'فتح الأندلس',
        isBoss: true,
        stars: 3,
        correctCount: 8,
        totalQuestions: 8,
        coinsAwarded: 200,
        playerName: 'طارق بن زياد',
        playerRank: 'فاتح الأندلس',
      );

      await tester.pumpWidget(
        _wrapRtl360(ShareActionBottomSheet(data: card)),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('viral_share_image_btn')));
        for (var i = 0; i < 40 && capturedPng == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();

      expect(capturedPng, isNotNull);
      expect(capturedPng!.length, greaterThan(100));
      // Verify standard PNG file header magic bytes (0x89 P N G)
      expect(capturedPng!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      expect(capturedCaption, contains('فتح الأندلس'));
      expect(capturedCaption, contains(ShareCardData.playStoreUrl));
      expect(
        ViralGrowthService.instance
            .getLocalShareStats()[ShareCardKind.conquestVictory.wireKey],
        1,
      );
    });

    testWidgets('ConquestBattleResultView shows victory share CTA only on victory',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const stage = ConquestStage(
        chapterId: 1,
        stageNumber: 10,
        title: 'فتح مكة',
        hijriDate: '8 هـ',
        microLore: 'دخل المسلمون مكة شاكرين حامدين.',
        fullStory: 'قصة الفتح الأعظم.',
        x: 0.5,
        y: 0.5,
        isBoss: true,
      );

      const victoryOutcome = ConquestStageOutcome(
        chapterId: 1,
        stageNumber: 10,
        starsEarned: 3,
        bestStars: 3,
        coinsAwarded: 150,
        scoreAdded: 300,
        isFirstClear: true,
        passed: true,
      );

      await tester.pumpWidget(
        _wrapRtl360(
          ConquestBattleResultView(
            stage: stage,
            outcome: victoryOutcome,
            correctCount: 8,
            totalQuestions: 8,
            bossShieldsDepleted: false,
            onRetry: () {},
            onReturnToMap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('conquest_share_victory_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);

      const defeatOutcome = ConquestStageOutcome(
        chapterId: 1,
        stageNumber: 10,
        starsEarned: 0,
        bestStars: 0,
        coinsAwarded: 0,
        scoreAdded: 0,
        isFirstClear: false,
        passed: false,
      );

      await tester.pumpWidget(
        _wrapRtl360(
          ConquestBattleResultView(
            stage: stage,
            outcome: defeatOutcome,
            correctCount: 2,
            totalQuestions: 8,
            bossShieldsDepleted: true,
            onRetry: () {},
            onReturnToMap: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('conquest_share_victory_btn')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Plan 12 — Native Android AppWidget & Deep Link Static Compliance', () {
    test('DailyWisdomWidgetProvider, XML resources, Manifest, MainActivity, and ProGuard are wired',
        () {
      final providerFile = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/widget/DailyWisdomWidgetProvider.kt',
      );
      final layoutFile = File(
        'android/app/src/main/res/layout/daily_wisdom_widget_layout.xml',
      );
      final infoFile = File(
        'android/app/src/main/res/xml/daily_wisdom_widget_info.xml',
      );
      final manifestFile = File('android/app/src/main/AndroidManifest.xml');
      final mainActivityFile = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/MainActivity.kt',
      );
      final proguardFile = File('android/app/proguard-rules.pro');

      expect(providerFile.existsSync(), isTrue);
      expect(layoutFile.existsSync(), isTrue);
      expect(infoFile.existsSync(), isTrue);

      final provider = providerFile.readAsStringSync();
      expect(provider, contains('FlutterSharedPreferences'));
      expect(provider, contains('ACTION_NEXT_QUOTE'));
      expect(provider, contains('PendingIntent.FLAG_IMMUTABLE'));
      expect(provider, contains('sahaba://quick-challenge'));
      expect(provider, contains('sahaba://library'));
      expect(provider, contains('triggerUpdateAll'));

      final manifest = manifestFile.readAsStringSync();
      expect(manifest, contains('android:scheme="sahaba"'));
      expect(manifest, contains('android:name=".widget.DailyWisdomWidgetProvider"'));
      expect(manifest, contains('android:exported="true"'));
      expect(manifest, contains('android.appwidget.action.APPWIDGET_UPDATE'));
      expect(manifest, contains('com.ahfad.alsahaba.battle.ACTION_NEXT_QUOTE'));

      final mainActivity = mainActivityFile.readAsStringSync();
      expect(mainActivity, contains('com.ahfad.alsahaba.battle/widget'));
      expect(mainActivity, contains('com.ahfad.alsahaba.battle/haptics'));
      expect(mainActivity, contains('override fun onNewIntent'));
      expect(mainActivity, contains('override fun getInitialRoute'));
      expect(mainActivity, contains('updateWidget'));
      expect(mainActivity, contains('requestPinWidget'));
      expect(mainActivity, contains('getInitialDeepLink'));
      expect(mainActivity, contains('configureEdgeToEdge'));

      final proguard = proguardFile.readAsStringSync();
      expect(proguard, contains('com.ahfad.alsahaba.battle.widget.**'));
    });
  });
}
