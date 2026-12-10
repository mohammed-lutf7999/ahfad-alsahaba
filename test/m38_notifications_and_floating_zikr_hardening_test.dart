import 'dart:io';

import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/services/notification_service.dart';
import 'package:ahfad_alsahaba/ui/screens/settings/floating_zikr_settings_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapRtl360(Widget home) {
  return MaterialApp(
    theme: ThemeData(extensions: const [AppCustomTheme.andalusianGold]),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: child!,
      ),
    ),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('M38 Notifications P0 Icon, R8 Keep & Boot Compliance', () {
    test('NotificationService uses valid drawable ic_stat_notification and never bare launcher_icon', () {
      expect(NotificationService.androidSmallIcon, equals('ic_stat_notification'));
      expect(
        NotificationService.expectedScheduledIds,
        equals({101, 102, 103, 104, 105, 106, 201, 202, 203}),
      );

      final dartSrc =
          File('lib/data/services/notification_service.dart').readAsStringSync();
      expect(dartSrc.contains("'launcher_icon'"), isFalse);
      expect(dartSrc.contains('pendingNotificationRequests'), isTrue);

      final iconXml = File(
        'android/app/src/main/res/drawable/ic_stat_notification.xml',
      );
      expect(iconXml.existsSync(), isTrue);
      expect(iconXml.readAsStringSync(), contains('#FFFFFFFF'));

      final keepXml = File('android/app/src/main/res/raw/keep.xml');
      expect(keepXml.existsSync(), isTrue);
      expect(keepXml.readAsStringSync(), contains('@drawable/ic_stat_notification'));

      // Critical R8 Full-Mode Gson TypeToken rules required by flutter_local_notifications
      final proguard = File('android/app/proguard-rules.pro').readAsStringSync();
      expect(proguard, contains('com.google.gson.reflect.TypeToken'));
      expect(proguard, contains('extends com.google.gson.reflect.TypeToken'));
      expect(proguard, contains('implements com.google.gson.TypeAdapterFactory'));
      expect(proguard, contains('@com.google.gson.annotations.SerializedName'));
    });

    testWidgets('Cold-start notification tap defers until HomeScreen calls markNavigationReady()', (tester) async {
      NotificationService.resetNavigationForTesting();
      final navKey = GlobalKey<NavigatorState>();
      String? pushedRoute;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          onGenerateRoute: (settings) {
            pushedRoute = settings.name;
            return MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: Text('Route: ${settings.name}')),
            );
          },
          home: const Scaffold(body: Text('Splash Placeholder')),
        ),
      );
      await tester.pumpAndSettle();

      NotificationService.configureNavigation(navKey, deferUntilReady: true);
      NotificationService.handleNotificationPayload('/library');
      await tester.pumpAndSettle();

      // Must NOT push over SplashScreen yet!
      expect(pushedRoute, isNull);
      expect(NotificationService.pendingRouteForTesting, equals('/library'));

      // Once HomeScreen marks navigation ready, route flushes immediately
      NotificationService.markNavigationReady();
      await tester.pumpAndSettle();

      expect(pushedRoute, equals('/library'));
      expect(NotificationService.pendingRouteForTesting, isNull);
      NotificationService.resetNavigationForTesting();
    });

    test('AndroidManifest includes QUICKBOOT_POWERON for both notification and overlay receivers with zero banned permissions', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        RegExp(r'android\.intent\.action\.QUICKBOOT_POWERON')
            .allMatches(manifest)
            .length,
        greaterThanOrEqualTo(2),
      );
      expect(manifest.contains('FOREGROUND_SERVICE'), isFalse);
      expect(manifest.contains('SCHEDULE_EXACT_ALARM'), isFalse);
      expect(manifest.contains('USE_EXACT_ALARM'), isFalse);
    });
  });

  group('M38 Floating Zikr Overlay Native & Settings Sheet Hardening', () {
    test('Native Kotlin overlay files enforce API 30+ WindowContext, 8.2s ANR safety ceiling, 12m lock-screen retry, and alarm self-heal', () {
      final configKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrConfig.kt',
      ).readAsStringSync();
      expect(configKt, contains('RETRY_LOCKED_SCREEN_MINUTES = 12'));
      expect(configKt, contains('fun hasPendingAlarm'));
      expect(configKt, contains('FLAG_NO_CREATE'));

      final receiverKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrReceiver.kt',
      ).readAsStringSync();
      expect(receiverKt, contains('QUICKBOOT_POWERON'));
      expect(receiverKt, contains('RETRY_LOCKED_SCREEN_MINUTES'));

      final controllerKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/overlay/FloatingZikrOverlayController.kt',
      ).readAsStringSync();
      expect(controllerKt, contains('createWindowContext'));
      expect(controllerKt, contains('SAFETY_FINISH_MS = 8200L'));
      expect(controllerKt, contains('Log.e('));

      final mainActivityKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivityKt, contains('"ensureArmed"'));
    });

    testWidgets('FloatingZikrSettingsSheet renders test notification button with zero overflow on 360dp and does NOT auto-re-enable on resume', (tester) async {
      SharedPreferences.setMockInitialValues({
        'floating_zikr_enabled': false,
        'floating_zikr_interval_minutes': 60,
        'daily_notifications_enabled': true,
      });
      await SharedPrefsService.init(forceReload: true);

      const channel = MethodChannel('com.ahfad.alsahaba.battle/overlay');
      int syncScheduleCalls = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          if (call.method == 'canDrawOverlays') return true;
          if (call.method == 'syncSchedule') {
            syncScheduleCalls++;
            return true;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      await tester.pumpWidget(
        _wrapRtl360(const Scaffold(body: FloatingZikrSettingsSheet())),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('floating_zikr_preview_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('daily_notif_test_btn')), findsOneWidget);

      // Simulate returning from another app while user kept overlay OFF -> MUST NOT auto-re-enable!
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(syncScheduleCalls, equals(0));
      expect(tester.takeException(), isNull);
    });
  });
}
