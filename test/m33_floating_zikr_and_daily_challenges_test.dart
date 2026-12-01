import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;

import 'package:ahfad_alsahaba/core/app_routes.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/daily_habit_models.dart';
import 'package:ahfad_alsahaba/data/models/quote_model.dart';
import 'package:ahfad_alsahaba/data/services/daily_challenge_service.dart';
import 'package:ahfad_alsahaba/data/services/floating_zikr_service.dart';
import 'package:ahfad_alsahaba/data/services/notification_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/ui/screens/daily/daily_challenge_hub_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/home/widgets/home_glory_panel.dart';
import 'package:ahfad_alsahaba/ui/screens/settings/floating_zikr_settings_sheet.dart';
import 'package:ahfad_alsahaba/ui/widgets/in_app_zikr_capsule.dart';

Widget _wrapRtl(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: const [AppCustomTheme.andalusianGold],
    ),
    onGenerateRoute: AppRoutes.generateRoute,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init(forceReload: true);
    await ProfileService.instance.init();
    await ProfileService.instance.createProfile(
      name: 'فارس المداومة',
      avatarIndex: 0,
    );
    FloatingZikrService.instance.resetForTesting();
    InAppZikrCapsule.dismissActive();
  });

  tearDown(() {
    InAppZikrCapsule.dismissActive();
  });

  group('M33 — Floating Zikr Service & Notification Hardening', () {
    test('FloatingZikrService merges quotes into pool & rate-limits in-app capsule',
        () async {
      final quotes = [
        Quote(
          id: 'q1',
          title: 'الصدق',
          author: 'أبو بكر الصديق',
          text: 'الصدق أمانة والكذب خيانة.',
          reference: 'الخطبة الأولى',
        ),
      ];
      await FloatingZikrService.instance.syncQuotesIntoOverlayPool(quotes);
      final stored = SharedPrefsService.getFloatingZikrPoolJson();
      expect(stored, isNotNull);
      expect(stored, contains('الصدق أمانة'));

      final t0 = DateTime(2026, 11, 30, 12, 0);
      expect(
        FloatingZikrService.instance.shouldAutoShowInAppCapsule(now: t0),
        isTrue,
      );
      expect(
        FloatingZikrService.instance.shouldAutoShowInAppCapsule(
          now: t0.add(const Duration(minutes: 2)),
        ),
        isFalse,
      );
      expect(
        FloatingZikrService.instance.shouldAutoShowInAppCapsule(
          now: t0.add(const Duration(minutes: 5)),
        ),
        isTrue,
      );

      await SharedPrefsService.setInAppZikrCapsuleEnabled(false);
      expect(
        FloatingZikrService.instance.shouldAutoShowInAppCapsule(
          now: t0.add(const Duration(minutes: 20)),
        ),
        isFalse,
      );
    });

    test('NotificationService resolves device timezone dynamically & allows new routes',
        () {
      final riyadh = NotificationService.resolveDeviceTimeZoneLocation(
        deviceOffset: const Duration(hours: 3),
      );
      final cairo = NotificationService.resolveDeviceTimeZoneLocation(
        deviceOffset: const Duration(hours: 2),
      );
      final utc = NotificationService.resolveDeviceTimeZoneLocation(
        deviceOffset: Duration.zero,
      );

      expect(riyadh.currentTimeZone.offset, const Duration(hours: 3).inMilliseconds);
      expect(cairo.currentTimeZone.offset, const Duration(hours: 2).inMilliseconds);
      expect(utc.currentTimeZone.offset, 0);

      expect(
        NotificationService.parseRouteFromPayload(AppRoutes.dailyChallenge),
        AppRoutes.dailyChallenge,
      );
      expect(
        NotificationService.parseRouteFromPayload(AppRoutes.library),
        AppRoutes.library,
      );
      expect(
        NotificationService.parseRouteFromPayload(null),
        AppRoutes.royalInbox,
      );
    });
  });

  group('M33 — Unified Daily Challenge & Friday-Resetting Weekly Quests', () {
    test('deterministic FNV-1a daily seed & Friday week anchor are invariant', () {
      final s1 = DailyChallengeService.deterministicSeedForDateKey('2026-11-30');
      final s2 = DailyChallengeService.deterministicSeedForDateKey('2026-11-30');
      final s3 = DailyChallengeService.deterministicSeedForDateKey('2026-12-01');
      expect(s1, equals(s2));
      expect(s1, isNot(equals(s3)));

      // Thursday 2026-12-03 belongs to Friday 2026-11-27 week;
      // Friday 2026-12-04 starts a brand new weekly quest cycle!
      final thuWeek = DailyChallengeService.weekKeyFor(DateTime(2026, 12, 3));
      final friWeek = DailyChallengeService.weekKeyFor(DateTime(2026, 12, 4));
      expect(thuWeek, 'wk_2026-11-27');
      expect(friWeek, 'wk_2026-12-04');
    });

    test('loadTodayQuestions loads 10 real distinct deterministic questions from bundled JSONs',
        () async {
      final d1 = DateTime(2026, 11, 30);
      final d2 = DateTime(2026, 12, 1);

      final q1a = await DailyChallengeService.instance.loadTodayQuestions(now: d1);
      final q1b = await DailyChallengeService.instance.loadTodayQuestions(now: d1);
      final q2 = await DailyChallengeService.instance.loadTodayQuestions(now: d2);

      expect(q1a.length, DailyChallengeService.dailyQuestionCount);
      expect(q1a.map((q) => q.id).toSet().length, 10);
      expect(q1a.map((q) => q.id).toList(), equals(q1b.map((q) => q.id).toList()));
      expect(q2.length, DailyChallengeService.dailyQuestionCount);
      expect(q1a.map((q) => q.id).toList(), isNot(equals(q2.map((q) => q.id).toList())));
      for (final q in q1a) {
        expect(q.questionText.trim(), isNotEmpty);
        expect(q.options.length, greaterThanOrEqualTo(2));
        expect(q.correctAnswerIndex, inInclusiveRange(0, q.options.length - 1));
      }
    });

    test('0-star attempt awards no coins and allows retry, and clearLocalState wipes habit progress',
        () async {
      final day = DateTime(2026, 12, 5, 10, 0);
      final startCoins = ProfileService.instance.activeProfile!.coins;

      // 3/10 -> 0 stars: must NOT mark day completed, must NOT award coins, must allow retry
      final failRec = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: 3,
        totalQuestions: 10,
        now: day,
      );
      expect(failRec.stars, 0);
      expect(failRec.coinsAwarded, 0);
      expect(ProfileService.instance.activeProfile!.coins, startCoins);
      final stateAfterFail = DailyChallengeService.instance.getState(now: day);
      expect(stateAfterFail.isTodayCompleted, isFalse);
      expect(stateAfterFail.dailyStreak, 0);
      expect(
        stateAfterFail.weeklyQuests
            .firstWhere((q) => q.type == WeeklyQuestType.dailyChallenges)
            .progress,
        0,
      );

      // Retrying and passing (7/10 -> 2 stars) succeeds and awards +100 coins
      final passRec = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: 7,
        totalQuestions: 10,
        now: day,
      );
      expect(passRec.stars, 2);
      expect(passRec.coinsAwarded, 100);
      expect(DailyChallengeService.instance.getState(now: day).isTodayCompleted, isTrue);
      expect(DailyChallengeService.instance.getState(now: day).dailyStreak, 1);

      // clearLocalState wipes daily & weekly progress completely (cross-account safety)
      await DailyChallengeService.instance.clearLocalState();
      final wiped = DailyChallengeService.instance.getState(now: day);
      expect(wiped.isTodayCompleted, isFalse);
      expect(wiped.dailyStreak, 0);
      expect(wiped.completedWeeklyCount, 0);
      expect(wiped.grandChestClaimed, isFalse);
    });

    test('completing daily challenge awards coins once, increments streak & unlocks weekly quests + grand chest',
        () async {
      final day1 = DateTime(2026, 11, 28, 10, 0);
      final day2 = DateTime(2026, 11, 29, 11, 0);
      final startCoins = ProfileService.instance.activeProfile!.coins;

      final r1 = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: 9,
        totalQuestions: 10,
        now: day1,
      );
      expect(r1.stars, 3);
      expect(r1.coinsAwarded, 120);
      final coinsAfterFirst = ProfileService.instance.activeProfile!.coins;
      expect(coinsAfterFirst, greaterThanOrEqualTo(startCoins + 120));

      // Replaying same day awards 0 extra coins (anti-farming guard)
      final replay = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: 10,
        totalQuestions: 10,
        now: day1,
      );
      expect(replay.coinsAwarded, 0);
      expect(ProfileService.instance.activeProfile!.coins, coinsAfterFirst);

      // Next consecutive day increments streak to 2 & completes Quest 1 (2/2)
      final r2 = await DailyChallengeService.instance.completeTodayChallenge(
        correctCount: 8,
        totalQuestions: 10,
        now: day2,
      );
      expect(r2.stars, 2);
      expect(r2.coinsAwarded, 100);
      expect(DailyChallengeService.instance.getState(now: day2).dailyStreak, 2);

      // Complete remaining 3 quests
      await DailyChallengeService.instance.recordGameplayProgress(
        correctAnswers: 10,
        libraryReads: 3,
        battlesWon: 1,
        now: day2,
      );

      final st = DailyChallengeService.instance.getState(now: day2);
      expect(st.completedWeeklyCount, 4);
      expect(st.canClaimGrandChest, isTrue);

      final q1Coins = await DailyChallengeService.instance.claimQuestReward(
        WeeklyQuestType.dailyChallenges,
        now: day2,
      );
      expect(q1Coins, 60);
      // Duplicate claim rejected
      expect(
        await DailyChallengeService.instance.claimQuestReward(
          WeeklyQuestType.dailyChallenges,
          now: day2,
        ),
        0,
      );

      final grandCoins =
          await DailyChallengeService.instance.claimGrandWeeklyChest(now: day2);
      expect(grandCoins, DailyHabitState.grandWeeklyChestCoins);
      expect(
        await DailyChallengeService.instance.claimGrandWeeklyChest(now: day2),
        0,
      );
    });
  });

  group('M33 — 360x800dp RTL Widget & Native Security Compliance', () {
    testWidgets('DailyChallengeHubScreen & FloatingZikrSettingsSheet render with zero overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapRtl(const DailyChallengeHubScreen()));
      await tester.pump();
      expect(find.byKey(const ValueKey('daily_challenge_start_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrapRtl(const Scaffold(body: FloatingZikrSettingsSheet())),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('floating_zikr_preview_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Stress-test HomeGloryPanel at 360dp with maximum trophy count & daily pill
      final highProfile = ProfileService.instance.activeProfile!;
      highProfile.trophies = 99999;
      await tester.pumpWidget(
        _wrapRtl(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: HomeGloryPanel(profile: highProfile, onRefresh: () {}),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('home_daily_challenge_pill')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('InAppZikrCapsule slides in from right edge and dismisses cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late BuildContext capturedCtx;
      await tester.pumpWidget(
        _wrapRtl(
          Scaffold(
            body: Builder(
              builder: (ctx) {
                capturedCtx = ctx;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pump();

      InAppZikrCapsule.show(capturedCtx);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byKey(const ValueKey('in_app_zikr_capsule')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('in_app_zikr_close_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('in_app_zikr_capsule')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('Native Floating Zikr Overlay, Manifest Security, Notification hygiene & Pubspec cleanup verified',
        () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final mainActivity = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/MainActivity.kt',
      ).readAsStringSync();
      final proguard = File('android/app/proguard-rules.pro').readAsStringSync();
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final notifSrc = File('lib/data/services/notification_service.dart')
          .readAsStringSync();

      // Native Overlay files exist
      expect(
        File('android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrConfig.kt')
            .existsSync(),
        isTrue,
      );
      final controllerSrc = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrOverlayController.kt',
      ).readAsStringSync();
      expect(controllerSrc, contains('capsuleWidthPx'));
      expect(controllerSrc, contains('FLAG_NOT_FOCUSABLE'));
      expect(controllerSrc, contains('removeViewImmediate'));
      expect(controllerSrc, contains('activeOnComplete'));
      expect(controllerSrc, contains('prev.animate().cancel()'));
      expect(
        File('android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrReceiver.kt')
            .existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/layout/floating_zikr_capsule_layout.xml')
            .existsSync(),
        isTrue,
      );

      // Manifest Security & Zero Foreground Service compliance
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, contains('android.permission.SYSTEM_ALERT_WINDOW'));
      expect(manifest, contains('android:name=".overlay.FloatingZikrReceiver"'));
      expect(manifest, isNot(contains('FOREGROUND_SERVICE')));
      expect(manifest, isNot(contains('SCHEDULE_EXACT_ALARM')));
      expect(manifest, isNot(contains('USE_EXACT_ALARM')));

      // MainActivity channel + ProGuard keep + Pubspec cleanup + Notification hygiene
      expect(mainActivity, contains('com.ahfad.alsahaba.battle/overlay'));
      expect(proguard, contains('com.ahfad.alsahaba.battle.overlay.**'));
      expect(pubspec, isNot(contains('screenshot:')));
      expect(notifSrc, isNot(contains('fullScreenIntent: true')));
    });
  });
}
