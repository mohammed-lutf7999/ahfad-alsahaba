import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
  
import '../../core/app_routes.dart';
import '../local/shared_prefs_service.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static Future<void>? _initFuture;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static String? _pendingRoute;
  static bool _isNavigationReady = true;

  static const Set<String> _allowedTapRoutes = {
    AppRoutes.royalInbox,
    AppRoutes.challenge,
    AppRoutes.guilds,
    AppRoutes.liveArena,
    AppRoutes.knightsStore,
    AppRoutes.gloryRoad,
    AppRoutes.home,
    AppRoutes.dailyChallenge,
    AppRoutes.library,
    AppRoutes.categories,
    AppRoutes.conquestMap,
    AppRoutes.puzzleOasis,
  };

  static const String androidSmallIcon = 'ic_stat_notification';
  static const Set<int> expectedScheduledIds = {101, 102, 103, 104, 105};
  static const String _channelId = 'quiz_notifications_v4';
  static const String _channelName = 'أذكار وتحديات أحفاد الصحابة';
  static const String _channelDescription =
      'تنبيهات الأذكار ومقولات السلف وتحدي اليوم ومهام الأسبوع';

  static const List<Map<String, String>> _dailySchedules = [
    {
      'id': '101',
      'hour': '8',
      'minute': '30',
      'title': '☀️ أذكار الصباح وقَبَس من السلف',
      'body':
          'أصبحنا وأصبح الملك لله — ابدأ يومك بذكر الله ومقولة مباركة من السلف الصالح في مكتبة الأحفاد.',
      'payload': AppRoutes.library,
    },
    {
      'id': '102',
      'hour': '14',
      'minute': '30',
      'title': '⚡ تحدي اليوم الموحّد جاهز الآن!',
      'body':
          '10 أسئلة يومية متجددة يتنافس فيها الفرسان اليوم — افتح التحدي واحصد مكافأة الدنانير المضاعفة!',
      'payload': AppRoutes.dailyChallenge,
    },
    {
      'id': '103',
      'hour': '18',
      'minute': '30',
      'title': '🌙 أذكار المساء وطمأنينة القلب',
      'body':
          '«سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ» — تصفّح أذكار المساء من المكتبة الآن.',
      'payload': AppRoutes.library,
    },
    {
      'id': '104',
      'hour': '21',
      'minute': '0',
      'title': '⚔️ حافظ على سلسلتك ومهام الأسبوع',
      'body':
          'لا تفوّت جولة الليلة ومهام الأسبوع الذهبية لفتح الصندوق الملكي ورفع رتبتك في مسار المجد!',
      'payload': AppRoutes.dailyChallenge,
    },
  ];

  static Future<void> init() {
    if (_isInitialized) return Future<void>.value();
    _initFuture ??= _initInternal().whenComplete(() {
      _initFuture = null;
    });
    return _initFuture!;
  }

  /// Resolves a timezone location matching the device's actual local UTC offset
  /// so players worldwide receive reminders at their own local clock time.
  @visibleForTesting
  static tz.Location resolveDeviceTimeZoneLocation({Duration? deviceOffset}) {
    final offset = deviceOffset ?? DateTime.now().timeZoneOffset;
    final offsetMs = offset.inMilliseconds;
    const preferredOrder = [
      'Asia/Riyadh',
      'Africa/Cairo',
      'Asia/Dubai',
      'Asia/Amman',
      'Asia/Baghdad',
      'Asia/Kuwait',
      'Africa/Casablanca',
      'Africa/Algiers',
      'Africa/Tunis',
      'Europe/Istanbul',
      'Europe/London',
      'Europe/Paris',
      'America/New_York',
      'Asia/Karachi',
      'Asia/Jakarta',
      'Asia/Kuala_Lumpur',
      'UTC',
    ];
    for (final name in preferredOrder) {
      final loc = tz.timeZoneDatabase.locations[name];
      if (loc != null && loc.currentTimeZone.offset == offsetMs) {
        return loc;
      }
    }
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == offsetMs) {
        return loc;
      }
    }
    return tz.timeZoneDatabase.locations['Asia/Riyadh'] ??
        tz.getLocation('UTC');
  }

  static Future<void> _initInternal({bool runSchedule = true}) async {
    try {
      tz_data.initializeTimeZones();
      try {
        tz.setLocalLocation(resolveDeviceTimeZoneLocation());
      } catch (e) {
        debugPrint('TimeZone setting error: $e');
        tz.setLocalLocation(tz.getLocation('UTC'));
      }

      const androidSettings = AndroidInitializationSettings(androidSmallIcon);
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      final initialized = await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );
      if (initialized == false) {
        debugPrint('CRITICAL: NotificationService plugin initialize returned false');
        return;
      }

      final launchDetails =
          await _notifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        final launchPayload = launchDetails?.notificationResponse?.payload;
        handleNotificationPayload(launchPayload);
      }

      await _createNotificationChannel();
      await _requestPermissions();
      _isInitialized = true;

      if (runSchedule) {
        await scheduleDailyNotifications();
      }

      debugPrint('NotificationService Initialized Successfully ✅');
    } catch (e) {
      debugPrint('CRITICAL: NotificationService init failed: $e');
    }
  }

  static Future<void> _createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    await _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  static Future<bool> ensurePermissionsGranted() async {
    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final alreadyEnabled =
            await androidPlugin.areNotificationsEnabled() ?? false;
        if (alreadyEnabled) return true;
        final requested =
            await androidPlugin.requestNotificationsPermission() ?? false;
        return requested ||
            (await androidPlugin.areNotificationsEnabled() ?? false);
      }

      final iosPlugin = _notifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        return await iosPlugin.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      return true;
    } catch (e) {
      debugPrint('Permission check/request error: $e');
      return false;
    }
  }

  static Future<void> _requestPermissions() async {
    await ensurePermissionsGranted();
  }

  static void configureNavigation(
    GlobalKey<NavigatorState> navigatorKey, {
    bool deferUntilReady = false,
  }) {
    _navigatorKey = navigatorKey;
    _isNavigationReady = !deferUntilReady;
    if (_isNavigationReady) {
      flushPendingNavigation();
    }
  }

  /// Marks the primary HomeShell mounted so any cold-start notification tap
  /// payload is pushed cleanly on top of HomeScreen (never racing SplashScreen).
  static void markNavigationReady() {
    _isNavigationReady = true;
    flushPendingNavigation();
  }

  @visibleForTesting
  static String? get pendingRouteForTesting => _pendingRoute;

  @visibleForTesting
  static void resetNavigationForTesting() {
    _navigatorKey = null;
    _pendingRoute = null;
    _isNavigationReady = true;
  }

  /// Parses an incoming notification payload (`/inbox`, `route:/inbox`, or JSON `{"route":"/inbox"}`)
  /// and accepts only safe in-app routes.
  static String? parseRouteFromPayload(String? rawPayload) {
    final trimmed = rawPayload?.trim() ?? '';
    if (trimmed.isEmpty) return AppRoutes.royalInbox;

    String candidate = trimmed;
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map && decoded['route'] != null) {
          candidate = decoded['route'].toString().trim();
        }
      } catch (_) {
        return null;
      }
    } else if (trimmed.toLowerCase().startsWith('route:')) {
      candidate = trimmed.substring(6).trim();
    }

    if (!candidate.startsWith('/')) return null;
    return _allowedTapRoutes.contains(candidate) ? candidate : null;
  }

  static void handleNotificationPayload(String? payload) {
    final route = parseRouteFromPayload(payload);
    if (route == null) return;
    _pendingRoute = route;
    flushPendingNavigation();
  }

  static void flushPendingNavigation() {
    if (!_isNavigationReady) return;
    final route = _pendingRoute;
    final nav = _navigatorKey?.currentState;
    if (route == null || nav == null) return;
    _pendingRoute = null;
    nav.pushNamed(route);
  }

  static void _onNotificationTap(NotificationResponse response) {
    debugPrint('User tapped notification: ${response.payload}');
    handleNotificationPayload(response.payload);
  }

  static Future<void> showInboxAlertNotification({
    required String title,
    required String body,
    String payload = AppRoutes.royalInbox,
  }) async {
    try {
      if (!_isInitialized) {
        await _initInternal(runSchedule: false);
        if (!_isInitialized) return;
      }
      await _notifications.show(
        777,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: androidSmallIcon,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('NotificationService showInboxAlert error: $e');
    }
  }

  static Future<bool> _hasAllExpectedPendingAlarms() async {
    try {
      final pending = await _notifications.pendingNotificationRequests();
      final pendingIds = pending.map((r) => r.id).toSet();
      return expectedScheduledIds.every(pendingIds.contains);
    } catch (e) {
      debugPrint('Pending notifications inspection notice: $e');
      return false;
    }
  }

  static Future<bool> scheduleDailyNotifications({bool force = false}) async {
    if (!SharedPrefsService.getDailyNotificationsEnabled()) {
      await cancelAllNotifications();
      return false;
    }

    if (!_isInitialized) {
      await _initInternal(runSchedule: false);
      if (!_isInitialized) return false;
    }

    final currentTzOffsetMin = DateTime.now().timeZoneOffset.inMinutes;
    if (!force &&
        SharedPrefsService.areDailyNotificationsScheduled() &&
        SharedPrefsService.getNotificationsTzOffsetMinutes() ==
            currentTzOffsetMin &&
        await _hasAllExpectedPendingAlarms()) {
      return true;
    }

    // Refresh local timezone in case the player travelled or DST shifted
    try {
      tz.setLocalLocation(resolveDeviceTimeZoneLocation());
    } catch (e) {
      debugPrint('TimeZone refresh notice: $e');
    }

    try {
      await _notifications.cancelAll();
    } catch (e) {
      debugPrint('Cancel notifications notice: $e');
    }

    var scheduledCount = 0;
    for (final item in _dailySchedules) {
      final ok = await _scheduleDailySlot(
        id: int.parse(item['id']!),
        hour: int.parse(item['hour']!),
        minute: int.parse(item['minute']!),
        title: item['title']!,
        body: item['body']!,
        payload: item['payload']!,
      );
      if (ok) scheduledCount++;
    }

    // Weekly Friday Guild Battle & Weekly Quests reset reminder (Friday 15:00 local)
    if (await _scheduleFridayReminder()) {
      scheduledCount++;
    }

    final allScheduled = scheduledCount == expectedScheduledIds.length;
    await SharedPrefsService.setDailyNotificationsScheduled(allScheduled);
    if (allScheduled) {
      await SharedPrefsService.setNotificationsTzOffsetMinutes(
        currentTzOffsetMin,
      );
      debugPrint(
        'Daily & Friday notifications scheduled ($scheduledCount/5, local timezone) ✅',
      );
    } else {
      debugPrint(
        'WARNING: Only $scheduledCount/${expectedScheduledIds.length} notifications scheduled',
      );
    }
    return allScheduled;
  }

  static Future<bool> _scheduleDailySlot({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String payload,
  }) async {
    try {
      final scheduledTime = _nextInstanceOfTime(hour, minute);
      await _notifications.zonedSchedule(
        id,
        title,
        body,
        scheduledTime,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: androidSmallIcon,
            enableVibration: true,
            playSound: true,
            styleInformation: BigTextStyleInformation(
              body,
              contentTitle: title,
            ),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule daily slot ($id) error: $e');
      return false;
    }
  }

  static Future<bool> _scheduleFridayReminder() async {
    try {
      var target = _nextInstanceOfTime(15, 0);
      while (target.weekday != DateTime.friday) {
        target = target.add(const Duration(days: 1));
      }
      const title = '🕌 جمعة مباركة • معركة الجمعة ومهام الأسبوع!';
      const body =
          'تجدّدت مهام الأسبوع الذهبية وانطلقت معركة الجمعة الكبرى — ادخل الميدان مع كتيبتك واحصد الدنانير!';
      await _notifications.zonedSchedule(
        105,
        title,
        body,
        target,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: androidSmallIcon,
            enableVibration: true,
            playSound: true,
            styleInformation: BigTextStyleInformation(body, contentTitle: title),
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: AppRoutes.guilds,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule Friday reminder error: $e');
      return false;
    }
  }

  static tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  static Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
    await SharedPrefsService.setDailyNotificationsScheduled(false);
  }

  static Future<bool> showTestNotification() async {
    try {
      if (!_isInitialized) {
        await _initInternal(runSchedule: false);
      }
      final granted = await ensurePermissionsGranted();
      if (!granted) return false;
      const title = '✨ أذكار وتحدي اليوم — أحفاد الصحابة';
      const body =
          'نظام الإشعارات الذكية يعمل بنجاح بتوقيت جهازك المحلي! ⚔️';
      await _notifications.show(
        999,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: androidSmallIcon,
            styleInformation: BigTextStyleInformation(body, contentTitle: title),
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: AppRoutes.dailyChallenge,
      );
      return true;
    } catch (e) {
      debugPrint('Test notification failed: $e');
      return false;
    }
  }
}
