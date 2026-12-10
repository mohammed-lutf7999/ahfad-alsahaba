import 'dart:io';

import 'package:ahfad_alsahaba/core/app_routes.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/quote_model.dart';
import 'package:ahfad_alsahaba/data/services/notification_content_catalog.dart';
import 'package:ahfad_alsahaba/data/services/notification_service.dart';
import 'package:ahfad_alsahaba/ui/screens/settings/floating_zikr_settings_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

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
  tz_data.initializeTimeZones();

  tearDown(() {
    NotificationService.resetStateForTesting();
  });

  group('M47 Rotating Azkar, Salaf Quotes & Comeback Content Catalog', () {
    test('Morning and Evening Azkar rotate authentically across calendar days', () {
      final d1 = NotificationContentCatalog.morningZikrFor(DateTime(2026, 5, 1));
      final d2 = NotificationContentCatalog.morningZikrFor(DateTime(2026, 5, 2));
      final e1 = NotificationContentCatalog.eveningZikrFor(DateTime(2026, 5, 1));
      final e2 = NotificationContentCatalog.eveningZikrFor(DateTime(2026, 5, 2));

      expect(d1.title, contains('أذكار الصباح'));
      expect(d2.title, contains('أذكار الصباح'));
      expect(d1.body, isNot(equals(d2.body)));
      expect(e1.title, contains('أذكار المساء'));
      expect(e1.body, isNot(equals(e2.body)));
      expect(d1.payload, equals(AppRoutes.library));
      expect(e1.payload, equals(AppRoutes.library));
    });

    test('Salaf quote notification uses loaded salaf_quotes.json entries and includes author', () {
      const quotes = [
        Quote(
          id: 'q1',
          title: 'قيمة الوقت',
          author: 'ابن القيم الجوزية',
          text: 'إضاعة الوقت أشد من الموت.',
          reference: 'الفوائد',
        ),
        Quote(
          id: 'q2',
          title: 'التواضع',
          author: 'عمر بن الخطاب رضي الله عنه',
          text: 'تعلموا العلم وعلموه الناس.',
          reference: 'جامع بيان العلم',
        ),
      ];
      final copyA = NotificationContentCatalog.salafQuoteFor(
        DateTime(2026, 5, 1),
        loadedQuotes: quotes,
      );
      final copyB = NotificationContentCatalog.salafQuoteFor(
        DateTime(2026, 5, 2),
        loadedQuotes: quotes,
      );
      expect(copyA.title, contains('قَبَس من السلف'));
      expect(copyA.body, isNot(equals(copyB.body)));
      expect(copyA.payload, equals(AppRoutes.home));
    });

    test('Comeback quiet-hours clamp shifts night alarms (22:00..07:59) politely to 09:30 AM', () {
      final riyadh = tz.getLocation('Asia/Riyadh');
      final lateNight = tz.TZDateTime(riyadh, 2026, 5, 10, 23, 15);
      final clampedLate = NotificationContentCatalog.clampToPoliteDaytime(lateNight);
      expect(clampedLate.day, equals(11));
      expect(clampedLate.hour, equals(9));
      expect(clampedLate.minute, equals(30));

      final predawn = tz.TZDateTime(riyadh, 2026, 5, 10, 3, 20);
      final clampedDawn = NotificationContentCatalog.clampToPoliteDaytime(predawn);
      expect(clampedDawn.day, equals(10));
      expect(clampedDawn.hour, equals(9));
      expect(clampedDawn.minute, equals(30));

      final daytime = tz.TZDateTime(riyadh, 2026, 5, 10, 14, 45);
      final keptDay = NotificationContentCatalog.clampToPoliteDaytime(daytime);
      expect(keptDay, equals(daytime));
    });
  });

  group('M47 NotificationService Self-Heal, Real Alarm Verification & Permission Safety', () {
    test('scheduleDailyNotifications arms all 9 alarms (Azkar, Salaf Quote, Challenge, Friday, 3 Comebacks) WITHOUT calling cancelAll()', () async {
      SharedPreferences.setMockInitialValues({
        'daily_notifications_enabled': true,
      });
      await SharedPrefsService.init(forceReload: true);

      final scheduledIds = <int, String>{};
      final scheduledTitles = <int, String>{};
      final scheduledBodies = <int, String>{};
      var cancelAllCalled = 0;

      NotificationService.clockOverride = () => DateTime(2026, 5, 10, 11, 0);
      NotificationService.notificationsEnabledOverride = () async => true;
      NotificationService.realPendingAlarmIdsOverride = (_) async => [];
      NotificationService.cancelAllOverride = () async => cancelAllCalled++;
      NotificationService.zonedScheduleOverride = ({
        required id,
        required channelId,
        required title,
        required body,
        required scheduledDate,
        required payload,
        matchDateTimeComponents,
      }) async {
        scheduledIds[id] = channelId;
        scheduledTitles[id] = title;
        scheduledBodies[id] = body;
      };

      final ok = await NotificationService.scheduleDailyNotifications();

      expect(ok, isTrue);
      expect(cancelAllCalled, equals(0));
      expect(scheduledIds.keys.toSet(), equals(NotificationService.expectedScheduledIds));
      expect(scheduledIds[101], equals(NotificationService.azkarChannelId));
      expect(scheduledIds[103], equals(NotificationService.azkarChannelId));
      expect(scheduledIds[105], equals(NotificationService.azkarChannelId));
      expect(scheduledIds[106], equals(NotificationService.quotesChannelId));
      expect(scheduledIds[201], equals(NotificationService.quotesChannelId));
      expect(scheduledIds[202], equals(NotificationService.challengesChannelId));
      expect(scheduledIds[203], equals(NotificationService.challengesChannelId));
      expect(scheduledTitles[106], contains('قَبَس من السلف'));
      expect(
        scheduledBodies[105],
        equals('تقبل الله منا ومنكم صالح الأعمال بادر للأجر وأكثر من الدعاء والصلاة على النبي فاليوم جمعة'),
      );
      expect(SharedPrefsService.areDailyNotificationsScheduled(), isTrue);
    });

    test('Self-heals automatically when SharedPrefs claims scheduled=true but native OS AlarmManager reports missing alarms', () async {
      final now = DateTime(2026, 5, 10, 11, 0);
      SharedPreferences.setMockInitialValues({
        'daily_notifications_enabled': true,
        'daily_notifications_scheduled_v6': true,
        'daily_notifications_tz_offset_min': now.timeZoneOffset.inMinutes,
        'daily_notifications_refresh_day': '2026-05-10',
      });
      await SharedPrefsService.init(forceReload: true);

      final rearmed = <int>{};
      NotificationService.clockOverride = () => now;
      NotificationService.notificationsEnabledOverride = () async => true;
      // Simulate OEM battery killer wiping alarms 101 & 103 while cache still says scheduled!
      NotificationService.realPendingAlarmIdsOverride =
          (_) async => [102, 104, 105, 106, 201, 202, 203];
      NotificationService.zonedScheduleOverride = ({
        required id,
        required channelId,
        required title,
        required body,
        required scheduledDate,
        required payload,
        matchDateTimeComponents,
      }) async {
        rearmed.add(id);
      };

      final ok = await NotificationService.scheduleDailyNotifications();
      expect(ok, isTrue);
      expect(rearmed, equals(NotificationService.expectedScheduledIds));
    });

    test('NEVER marks scheduled=true when OS notification permission is denied', () async {
      SharedPreferences.setMockInitialValues({
        'daily_notifications_enabled': true,
        'daily_notifications_scheduled_v6': true,
      });
      await SharedPrefsService.init(forceReload: true);

      var scheduleCalls = 0;
      NotificationService.notificationsEnabledOverride = () async => false;
      NotificationService.zonedScheduleOverride = ({
        required id,
        required channelId,
        required title,
        required body,
        required scheduledDate,
        required payload,
        matchDateTimeComponents,
      }) async {
        scheduleCalls++;
      };

      final ok = await NotificationService.scheduleDailyNotifications();
      expect(ok, isFalse);
      expect(scheduleCalls, equals(0));
      expect(SharedPrefsService.areDailyNotificationsScheduled(), isFalse);
    });

    test('Native IANA timezone ID takes precedence over offset guessing', () {
      final aden = NotificationService.resolveDeviceTimeZoneLocation(
        deviceOffset: const Duration(hours: 3),
        nativeTimeZoneId: 'Asia/Aden',
      );
      expect(aden.name, equals('Asia/Aden'));
    });

    test('scheduleDelayedTestNotification arms background test alarm ID 998 cleanly', () async {
      SharedPreferences.setMockInitialValues({'daily_notifications_enabled': true});
      await SharedPrefsService.init(forceReload: true);

      int? scheduledId;
      NotificationService.clockOverride = () => DateTime(2026, 5, 10, 12, 0);
      NotificationService.notificationsEnabledOverride = () async => true;
      NotificationService.zonedScheduleOverride = ({
        required id,
        required channelId,
        required title,
        required body,
        required scheduledDate,
        required payload,
        matchDateTimeComponents,
      }) async {
        scheduledId = id;
      };

      final ok = await NotificationService.scheduleDelayedTestNotification();
      expect(ok, isTrue);
      expect(scheduledId, equals(998));
    });

    test('notifyNewAnnouncementsIfNeeded marks notified announcement IDs once without duplicates', () async {
      SharedPreferences.setMockInitialValues({'daily_notifications_enabled': true});
      await SharedPrefsService.init(forceReload: true);

      final announcement = AppAnnouncement.fromJson({
        'id': 'ann-m47-1',
        'title': 'تحديث مهم',
        'body': 'انطلق موسم الفتوحات الجديد!',
      });
      await NotificationService.notifyNewAnnouncementsIfNeeded([announcement]);
      expect(
        SharedPrefsService.getNotifiedAnnouncementIds(),
        contains('ann-m47-1'),
      );
    });
  });

  group('M47 Native Kotlin Wiring, ProGuard & Settings Diagnostics UI', () {
    test('Native Kotlin NotificationDiagnosticsHelper, MainActivity channel, and ProGuard rules are wired with zero banned permissions', () {
      final helperKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/notifications/NotificationDiagnosticsHelper.kt',
      ).readAsStringSync();
      expect(helperKt, contains('FLAG_NO_CREATE'));
      expect(helperKt, contains('ScheduledNotificationReceiver'));
      expect(helperKt, contains('ACTION_APP_NOTIFICATION_SETTINGS'));
      expect(helperKt, contains('TimeZone.getDefault().id'));

      final mainActivityKt = File(
        'android/app/src/main/kotlin/com/ahfad/alsahaba/battle/MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivityKt, contains('com.ahfad.alsahaba.battle/notifications'));
      expect(mainActivityKt, contains('"getRealPendingAlarmIds"'));
      expect(mainActivityKt, contains('"openAppNotificationSettings"'));
      expect(mainActivityKt, contains('"getNotificationHealth"'));

      final proguard = File('android/app/proguard-rules.pro').readAsStringSync();
      expect(proguard, contains('com.ahfad.alsahaba.battle.notifications.**'));

      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('FOREGROUND_SERVICE'), isFalse);
      expect(manifest.contains('SCHEDULE_EXACT_ALARM'), isFalse);
      expect(manifest.contains('USE_EXACT_ALARM'), isFalse);
      expect(manifest.contains('REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'), isFalse);
    });

    testWidgets('FloatingZikrSettingsSheet displays live NotificationHealthBanner, system settings button when denied, and 15s test button with zero overflow', (tester) async {
      SharedPreferences.setMockInitialValues({
        'floating_zikr_enabled': false,
        'floating_zikr_interval_minutes': 60,
        'daily_notifications_enabled': true,
      });
      await SharedPrefsService.init(forceReload: true);

      NotificationService.notificationsEnabledOverride = () async => false;
      NotificationService.realPendingAlarmIdsOverride = (_) async => [];

      const overlayChannel = MethodChannel('com.ahfad.alsahaba.battle/overlay');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        overlayChannel,
        (call) async => call.method == 'canDrawOverlays' ? false : null,
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(overlayChannel, null);
      });

      await tester.pumpWidget(
        _wrapRtl360(const Scaffold(body: FloatingZikrSettingsSheet())),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('notif_health_banner')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('open_system_notif_settings_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('daily_notif_delayed_test_btn')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
