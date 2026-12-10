import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/app_routes.dart';
import '../local/shared_prefs_service.dart';
import '../models/app_control_models.dart';
import '../models/quote_model.dart';
import 'notification_content_catalog.dart';
import 'quote_service.dart';

/// Live diagnostic snapshot of Android/iOS notification permissions, channels,
/// timezone, and REAL OS AlarmManager PendingIntents.
class NotificationHealthSnapshot {
  final bool notificationsEnabled;
  final int realArmedCount;
  final int expectedCount;
  final String deviceTimeZoneId;
  final List<String> mutedChannels;
  final bool ignoringBatteryOptimizations;

  const NotificationHealthSnapshot({
    required this.notificationsEnabled,
    required this.realArmedCount,
    required this.expectedCount,
    required this.deviceTimeZoneId,
    required this.mutedChannels,
    required this.ignoringBatteryOptimizations,
  });

  bool get isFullyHealthy =>
      notificationsEnabled &&
      mutedChannels.isEmpty &&
      realArmedCount >= expectedCount;
}

typedef ScheduledSlotRecorder = Future<void> Function({
  required int id,
  required String channelId,
  required String title,
  required String body,
  required tz.TZDateTime scheduledDate,
  required String payload,
  DateTimeComponents? matchDateTimeComponents,
});

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const MethodChannel _nativeChannel = MethodChannel(
    'com.ahfad.alsahaba.battle/notifications',
  );

  static bool _isInitialized = false;
  static Future<void>? _initFuture;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static String? _pendingRoute;
  static bool _isNavigationReady = true;
  static bool _hasPromptedPermissionThisSession = false;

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
  static const Color _royalGoldAccent = Color(0xFFD4AF37);

  /// 6 recurring daily/weekly slots (101..106) + 3 smart sliding comeback
  /// reminders (201: +24h, 202: +72h, 203: +7d).
  static const Set<int> expectedScheduledIds = {
    101,
    102,
    103,
    104,
    105,
    106,
    201,
    202,
    203,
  };

  static const String azkarChannelId = 'azkar_daily_v5';
  static const String azkarChannelName = 'أذكار الصباح والمساء';
  static const String azkarChannelDescription =
      'تنبيهات أذكار الصباح والمساء المتجددة بتوقيت جهازك المحلي';

  static const String quotesChannelId = 'salaf_quotes_v5';
  static const String quotesChannelName = 'مقولات السلف والحِكَم';
  static const String quotesChannelDescription =
      'قَبَس يومي من أقوال السلف الصالح والحكم المأثورة على الشريط العلوي';

  static const String challengesChannelId = 'reengagement_challenges_v5';
  static const String challengesChannelName = 'التحديات والتذكير بالعودة';
  static const String challengesChannelDescription =
      'تحدي اليوم، معركة الجمعة، الرسائل الملكية، وتذكير العودة إلى التطبيق';

  @visibleForTesting
  static ScheduledSlotRecorder? zonedScheduleOverride;

  @visibleForTesting
  static Future<bool> Function()? notificationsEnabledOverride;

  @visibleForTesting
  static Future<List<int>?> Function(List<int> ids)? realPendingAlarmIdsOverride;

  @visibleForTesting
  static Future<void> Function()? cancelAllOverride;

  @visibleForTesting
  static DateTime Function()? clockOverride;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static DateTime _nowLocal() => clockOverride?.call() ?? DateTime.now();

  static String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static Future<void> init({bool requestPermission = false}) {
    if (_isInitialized) return Future<void>.value();
    _initFuture ??= _initInternal(
      requestPermission: requestPermission,
      runSchedule: true,
    ).whenComplete(() {
      _initFuture = null;
    });
    return _initFuture!;
  }

  /// Resolves a timezone location matching the device's actual local UTC offset
  /// (or exact native IANA ID when provided) so players worldwide receive
  /// reminders at their own local clock time.
  @visibleForTesting
  static tz.Location resolveDeviceTimeZoneLocation({
    Duration? deviceOffset,
    String? nativeTimeZoneId,
  }) {
    final trimmedNative = nativeTimeZoneId?.trim();
    if (trimmedNative != null && trimmedNative.isNotEmpty) {
      final exact = tz.timeZoneDatabase.locations[trimmedNative];
      if (exact != null) return exact;
    }

    final offset = deviceOffset ?? _nowLocal().timeZoneOffset;
    final offsetMs = offset.inMilliseconds;
    const preferredOrder = [
      'Asia/Riyadh',
      'Africa/Cairo',
      'Asia/Dubai',
      'Asia/Amman',
      'Asia/Baghdad',
      'Asia/Kuwait',
      'Asia/Aden',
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

  static Future<String?> _fetchNativeTimeZoneId() async {
    if (!_isAndroid) return null;
    try {
      final id = await _nativeChannel.invokeMethod<String>('getDeviceTimeZoneId');
      return (id != null && id.trim().isNotEmpty) ? id.trim() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _refreshLocalTimeZone() async {
    try {
      final nativeId = await _fetchNativeTimeZoneId();
      tz.setLocalLocation(
        resolveDeviceTimeZoneLocation(nativeTimeZoneId: nativeId),
      );
    } catch (e) {
      debugPrint('TimeZone refresh error: $e');
      try {
        tz.setLocalLocation(tz.getLocation('UTC'));
      } catch (_) {
        // Ignore if timezone database not ready
      }
    }
  }

  static Future<void> _initInternal({
    required bool requestPermission,
    required bool runSchedule,
  }) async {
    try {
      tz_data.initializeTimeZones();
      await _refreshLocalTimeZone();

      const androidSettings = AndroidInitializationSettings(androidSmallIcon);
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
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

      await _createNotificationChannels();
      _isInitialized = true;

      if (requestPermission) {
        await ensurePermissionsGranted();
      }

      if (runSchedule) {
        final enabled = await areNotificationsEnabled();
        if (enabled) {
          await scheduleDailyNotifications();
        }
      }

      debugPrint('NotificationService Initialized Successfully ✅');
    } catch (e) {
      debugPrint('CRITICAL: NotificationService init failed: $e');
    }
  }

  static Future<void> _createNotificationChannels() async {
    final androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    const channels = [
      AndroidNotificationChannel(
        azkarChannelId,
        azkarChannelName,
        description: azkarChannelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
      AndroidNotificationChannel(
        quotesChannelId,
        quotesChannelName,
        description: quotesChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
      AndroidNotificationChannel(
        challengesChannelId,
        challengesChannelName,
        description: challengesChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    ];

    for (final channel in channels) {
      await androidPlugin.createNotificationChannel(channel);
    }
  }

  /// Non-prompting read-only check of OS notification permission.
  static Future<bool> areNotificationsEnabled() async {
    if (notificationsEnabledOverride != null) {
      return notificationsEnabledOverride!();
    }
    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return await androidPlugin.areNotificationsEnabled() ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('areNotificationsEnabled check error: $e');
      return false;
    }
  }

  /// Requests OS notification permission cleanly (Android 13..16 `POST_NOTIFICATIONS`
  /// or iOS alert/badge/sound) only when the Activity is visible & focused.
  static Future<bool> ensurePermissionsGranted() async {
    if (notificationsEnabledOverride != null) {
      return notificationsEnabledOverride!();
    }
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

  /// Called from `HomeScreen` once mounted & focused (never during SplashScreen).
  /// Requests OS permission cleanly once per session if missing, then arms all
  /// Azkar, Salaf Quote, Daily Challenge, Friday, and Comeback alarms.
  static Future<bool> ensurePermissionsAndSchedule({bool force = false}) async {
    if (!SharedPrefsService.getDailyNotificationsEnabled()) {
      await cancelAllNotifications();
      return false;
    }

    if (!_isInitialized && zonedScheduleOverride == null) {
      await _initInternal(requestPermission: false, runSchedule: false);
      if (!_isInitialized) return false;
    }

    var granted = await areNotificationsEnabled();
    if (!granted && !_hasPromptedPermissionThisSession) {
      _hasPromptedPermissionThisSession = true;
      granted = await ensurePermissionsGranted();
    }

    if (!granted) {
      await SharedPrefsService.setDailyNotificationsScheduled(false);
      return false;
    }

    return scheduleDailyNotifications(force: force);
  }

  static Future<bool> openAppNotificationSettings() async {
    if (!_isAndroid) return false;
    try {
      return await _nativeChannel.invokeMethod<bool>(
            'openAppNotificationSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('openAppNotificationSettings notice: $e');
      return false;
    }
  }

  static Future<NotificationHealthSnapshot> getNotificationHealth() async {
    final expectedIds = expectedScheduledIds.toList()..sort();
    if (_isAndroid &&
        notificationsEnabledOverride == null &&
        realPendingAlarmIdsOverride == null) {
      try {
        final raw = await _nativeChannel.invokeMapMethod<String, dynamic>(
          'getNotificationHealth',
          {'ids': expectedIds},
        );
        if (raw != null) {
          final realIds = (raw['realPendingIds'] as List<dynamic>? ?? const [])
              .whereType<num>()
              .map((n) => n.toInt())
              .toSet();
          final muted = (raw['mutedChannels'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
          return NotificationHealthSnapshot(
            notificationsEnabled: raw['notificationsEnabled'] == true,
            realArmedCount:
                expectedScheduledIds.where(realIds.contains).length,
            expectedCount: expectedScheduledIds.length,
            deviceTimeZoneId: (raw['deviceTimeZoneId'] ?? 'UTC').toString(),
            mutedChannels: muted,
            ignoringBatteryOptimizations:
                raw['ignoringBatteryOptimizations'] == true,
          );
        }
      } catch (e) {
        debugPrint('getNotificationHealth native notice: $e');
      }
    }

    final enabled = await areNotificationsEnabled();
    final armedIds = await _getRealPendingAlarmIds(expectedIds);
    return NotificationHealthSnapshot(
      notificationsEnabled: enabled,
      realArmedCount:
          expectedScheduledIds.where((armedIds ?? const <int>[]).contains).length,
      expectedCount: expectedScheduledIds.length,
      deviceTimeZoneId: _safeLocalTimeZoneName(),
      mutedChannels: const [],
      ignoringBatteryOptimizations: true,
    );
  }

  static String _safeLocalTimeZoneName() {
    try {
      return tz.local.name;
    } catch (_) {
      return 'UTC';
    }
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

  @visibleForTesting
  static void resetStateForTesting() {
    resetNavigationForTesting();
    _isInitialized = false;
    _initFuture = null;
    _hasPromptedPermissionThisSession = false;
    zonedScheduleOverride = null;
    notificationsEnabledOverride = null;
    realPendingAlarmIdsOverride = null;
    cancelAllOverride = null;
    clockOverride = null;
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

  static AndroidNotificationDetails _buildAndroidDetails({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required Importance importance,
    required String title,
    required String body,
    String? summaryText,
  }) {
    return AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: importance,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      color: _royalGoldAccent,
      icon: androidSmallIcon,
      ticker: title,
      enableVibration: true,
      playSound: true,
      channelShowBadge: true,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: summaryText,
      ),
    );
  }

  static Future<void> showInboxAlertNotification({
    required String title,
    required String body,
    String payload = AppRoutes.royalInbox,
  }) async {
    try {
      if (!SharedPrefsService.getDailyNotificationsEnabled()) return;
      if (!_isInitialized) {
        await _initInternal(requestPermission: false, runSchedule: false);
        if (!_isInitialized) return;
      }
      if (!await areNotificationsEnabled()) return;
      await _notifications.show(
        777,
        title,
        body,
        NotificationDetails(
          android: _buildAndroidDetails(
            channelId: challengesChannelId,
            channelName: challengesChannelName,
            channelDescription: challengesChannelDescription,
            importance: Importance.max,
            title: title,
            body: body,
            summaryText: 'الرسائل الملكية',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('NotificationService showInboxAlert error: $e');
    }
  }

  /// Surfaces at most one OS status-bar alert per newly arrived unseen Royal
  /// Inbox announcement so players never miss official broadcasts or rewards.
  static Future<void> notifyNewAnnouncementsIfNeeded(
    List<AppAnnouncement> pendingAnnouncements,
  ) async {
    if (pendingAnnouncements.isEmpty) return;
    if (!SharedPrefsService.getDailyNotificationsEnabled()) return;

    final alreadyNotified = SharedPrefsService.getNotifiedAnnouncementIds();
    final unseenFresh = pendingAnnouncements
        .where(
          (a) =>
              a.id.trim().isNotEmpty &&
              !alreadyNotified.contains(a.id.trim()),
        )
        .toList();
    if (unseenFresh.isEmpty) return;

    final first = unseenFresh.first;
    await SharedPrefsService.markAnnouncementNotified(first.id);
    await showInboxAlertNotification(
      title: first.title.trim().isNotEmpty
          ? '👑 ${first.title.trim()}'
          : '👑 رسالة جديدة في الصندوق الملكي',
      body: first.body.trim().isNotEmpty
          ? first.body.trim()
          : 'لديك إشعار جديد في معركة أحفاد الصحابة — افتح الصندوق الملكي للاطلاع.',
      payload: AppRoutes.royalInbox,
    );
  }

  /// Queries REAL Android AlarmManager PendingIntents (`FLAG_NO_CREATE`) rather
  /// than trusting flutter_local_notifications' SharedPreferences JSON cache.
  static Future<List<int>?> _getRealPendingAlarmIds(List<int> ids) async {
    if (realPendingAlarmIdsOverride != null) {
      return realPendingAlarmIdsOverride!(ids);
    }
    if (_isAndroid) {
      try {
        final raw = await _nativeChannel.invokeListMethod<dynamic>(
          'getRealPendingAlarmIds',
          {'ids': ids},
        );
        if (raw != null) {
          return raw.whereType<num>().map((e) => e.toInt()).toList();
        }
      } catch (e) {
        debugPrint('Native realPendingAlarmIds check fallback: $e');
      }
    }
    try {
      final pending = await _notifications.pendingNotificationRequests();
      return pending.map((r) => r.id).toList();
    } catch (e) {
      debugPrint('Pending notifications inspection notice: $e');
      return null;
    }
  }

  static Future<bool> _hasAllRealPendingAlarms() async {
    final activeIds =
        await _getRealPendingAlarmIds(expectedScheduledIds.toList());
    if (activeIds == null) return false;
    final activeSet = activeIds.toSet();
    return expectedScheduledIds.every(activeSet.contains);
  }

  static Future<bool> scheduleDailyNotifications({
    bool force = false,
    List<Quote>? quotesOverride,
  }) async {
    if (!SharedPrefsService.getDailyNotificationsEnabled()) {
      await cancelAllNotifications();
      return false;
    }

    if (!_isInitialized && zonedScheduleOverride == null) {
      await _initInternal(requestPermission: false, runSchedule: false);
      if (!_isInitialized) return false;
    }

    if (!await areNotificationsEnabled()) {
      await SharedPrefsService.setDailyNotificationsScheduled(false);
      return false;
    }

    try {
      tz_data.initializeTimeZones();
    } catch (_) {
      // Already initialized
    }
    await _refreshLocalTimeZone();

    final now = _nowLocal();
    final currentTzOffsetMin = now.timeZoneOffset.inMinutes;
    final todayKey = _dayKey(now);
    final quotes = quotesOverride ?? QuoteService.instance.allQuotes;

    final alarmsHealthy = !force &&
        SharedPrefsService.areDailyNotificationsScheduled() &&
        SharedPrefsService.getNotificationsTzOffsetMinutes() ==
            currentTzOffsetMin &&
        SharedPrefsService.getNotificationsRefreshDay() == todayKey &&
        await _hasAllRealPendingAlarms();

    if (alarmsHealthy) {
      // Still slide comeback reminders forward on every active visit so active
      // players only receive return-to-app reminders when genuinely absent.
      await _scheduleComebackReminders(now: now, loadedQuotes: quotes);
      return true;
    }

    // IMPORTANT: Never call `_notifications.cancelAll()` during refresh —
    // `zonedSchedule` atomically updates each PendingIntent (`FLAG_UPDATE_CURRENT`)
    // without wiping active unread notifications from the user's status bar.
    var scheduledCount = 0;

    final morning = NotificationContentCatalog.morningZikrFor(now);
    if (await _scheduleZonedSlot(
      id: 101,
      channelId: azkarChannelId,
      channelName: azkarChannelName,
      channelDescription: azkarChannelDescription,
      importance: Importance.max,
      title: morning.title,
      body: morning.body,
      summaryText: morning.summaryText,
      scheduledDate: _nextInstanceOfTime(8, 0),
      payload: morning.payload,
      matchDateTimeComponents: DateTimeComponents.time,
    )) {
      scheduledCount++;
    }

    final salafQuote = NotificationContentCatalog.salafQuoteFor(
      now,
      loadedQuotes: quotes,
    );
    if (await _scheduleZonedSlot(
      id: 106,
      channelId: quotesChannelId,
      channelName: quotesChannelName,
      channelDescription: quotesChannelDescription,
      importance: Importance.high,
      title: salafQuote.title,
      body: salafQuote.body,
      summaryText: salafQuote.summaryText,
      scheduledDate: _nextInstanceOfTime(12, 30),
      payload: salafQuote.payload,
      matchDateTimeComponents: DateTimeComponents.time,
    )) {
      scheduledCount++;
    }

    if (await _scheduleZonedSlot(
      id: 102,
      channelId: challengesChannelId,
      channelName: challengesChannelName,
      channelDescription: challengesChannelDescription,
      importance: Importance.high,
      title: '⚡ تحدي اليوم الموحّد جاهز الآن!',
      body:
          '10 أسئلة يومية متجددة يتنافس فيها الفرسان اليوم — افتح التحدي واحصد مكافأة الدنانير المضاعفة!',
      summaryText: 'تحدي اليوم',
      scheduledDate: _nextInstanceOfTime(14, 30),
      payload: AppRoutes.dailyChallenge,
      matchDateTimeComponents: DateTimeComponents.time,
    )) {
      scheduledCount++;
    }

    final evening = NotificationContentCatalog.eveningZikrFor(now);
    if (await _scheduleZonedSlot(
      id: 103,
      channelId: azkarChannelId,
      channelName: azkarChannelName,
      channelDescription: azkarChannelDescription,
      importance: Importance.max,
      title: evening.title,
      body: evening.body,
      summaryText: evening.summaryText,
      scheduledDate: _nextInstanceOfTime(18, 0),
      payload: evening.payload,
      matchDateTimeComponents: DateTimeComponents.time,
    )) {
      scheduledCount++;
    }

    if (await _scheduleZonedSlot(
      id: 104,
      channelId: challengesChannelId,
      channelName: challengesChannelName,
      channelDescription: challengesChannelDescription,
      importance: Importance.high,
      title: '⚔️ حافظ على سلسلتك ومهام الأسبوع',
      body:
          'لا تفوّت جولة الليلة ومهام الأسبوع الذهبية لفتح الصندوق الملكي ورفع رتبتك في مسار المجد!',
      summaryText: 'سلسلة التحدي',
      scheduledDate: _nextInstanceOfTime(21, 0),
      payload: AppRoutes.dailyChallenge,
      matchDateTimeComponents: DateTimeComponents.time,
    )) {
      scheduledCount++;
    }

    if (await _scheduleFridayReminder()) {
      scheduledCount++;
    }

    scheduledCount += await _scheduleComebackReminders(
      now: now,
      loadedQuotes: quotes,
    );

    final allScheduled = scheduledCount == expectedScheduledIds.length;
    await SharedPrefsService.setDailyNotificationsScheduled(allScheduled);
    if (allScheduled) {
      await SharedPrefsService.setNotificationsTzOffsetMinutes(
        currentTzOffsetMin,
      );
      await SharedPrefsService.setNotificationsRefreshDay(todayKey);
      debugPrint(
        'Daily Azkar, Salaf Quotes & Comeback notifications armed ($scheduledCount/${expectedScheduledIds.length}, tz=${_safeLocalTimeZoneName()}) ✅',
      );
    } else {
      debugPrint(
        'WARNING: Only $scheduledCount/${expectedScheduledIds.length} notifications scheduled',
      );
    }
    return allScheduled;
  }

  /// Refreshes the daily Salaf Quote notification (`106`) and 24h comeback
  /// quote (`201`) once `QuoteService` finishes loading `salaf_quotes.json`.
  static Future<void> refreshQuoteNotifications(List<Quote> loadedQuotes) async {
    if (loadedQuotes.isEmpty) return;
    if (!SharedPrefsService.getDailyNotificationsEnabled()) return;
    if (!_isInitialized && zonedScheduleOverride == null) return;
    if (!await areNotificationsEnabled()) return;

    final now = _nowLocal();
    final salafQuote = NotificationContentCatalog.salafQuoteFor(
      now,
      loadedQuotes: loadedQuotes,
    );
    await _scheduleZonedSlot(
      id: 106,
      channelId: quotesChannelId,
      channelName: quotesChannelName,
      channelDescription: quotesChannelDescription,
      importance: Importance.high,
      title: salafQuote.title,
      body: salafQuote.body,
      summaryText: salafQuote.summaryText,
      scheduledDate: _nextInstanceOfTime(12, 30),
      payload: salafQuote.payload,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    await _scheduleComebackReminders(now: now, loadedQuotes: loadedQuotes);
  }

  static Future<int> _scheduleComebackReminders({
    required DateTime now,
    required List<Quote> loadedQuotes,
  }) async {
    var count = 0;
    final tzNow = tz.TZDateTime.from(now, tz.local);

    final copy24h = NotificationContentCatalog.comeback24hCopy(
      now,
      loadedQuotes: loadedQuotes,
    );
    final at24h = NotificationContentCatalog.clampToPoliteDaytime(
      tzNow.add(const Duration(hours: 24)),
    );
    if (await _scheduleZonedSlot(
      id: 201,
      channelId: quotesChannelId,
      channelName: quotesChannelName,
      channelDescription: quotesChannelDescription,
      importance: Importance.high,
      title: copy24h.title,
      body: copy24h.body,
      summaryText: copy24h.summaryText,
      scheduledDate: at24h,
      payload: copy24h.payload,
    )) {
      count++;
    }

    final at72h = NotificationContentCatalog.clampToPoliteDaytime(
      tzNow.add(const Duration(hours: 72)),
    );
    if (await _scheduleZonedSlot(
      id: 202,
      channelId: challengesChannelId,
      channelName: challengesChannelName,
      channelDescription: challengesChannelDescription,
      importance: Importance.high,
      title: NotificationContentCatalog.comeback72hCopy.title,
      body: NotificationContentCatalog.comeback72hCopy.body,
      summaryText: NotificationContentCatalog.comeback72hCopy.summaryText,
      scheduledDate: at72h,
      payload: NotificationContentCatalog.comeback72hCopy.payload,
    )) {
      count++;
    }

    final at7d = NotificationContentCatalog.clampToPoliteDaytime(
      tzNow.add(const Duration(days: 7)),
    );
    if (await _scheduleZonedSlot(
      id: 203,
      channelId: challengesChannelId,
      channelName: challengesChannelName,
      channelDescription: challengesChannelDescription,
      importance: Importance.high,
      title: NotificationContentCatalog.comeback7dCopy.title,
      body: NotificationContentCatalog.comeback7dCopy.body,
      summaryText: NotificationContentCatalog.comeback7dCopy.summaryText,
      scheduledDate: at7d,
      payload: NotificationContentCatalog.comeback7dCopy.payload,
    )) {
      count++;
    }

    return count;
  }

  static Future<bool> _scheduleFridayReminder() async {
    var target = _nextInstanceOfTime(15, 0);
    while (target.weekday != DateTime.friday) {
      target = target.add(const Duration(days: 1));
    }
    return _scheduleZonedSlot(
      id: 105,
      channelId: challengesChannelId,
      channelName: challengesChannelName,
      channelDescription: challengesChannelDescription,
      importance: Importance.high,
      title: '🕌 جمعة مباركة • معركة الجمعة ومهام الأسبوع!',
      body:
          'تجدّدت مهام الأسبوع الذهبية وانطلقت معركة الجمعة الكبرى — ادخل الميدان مع كتيبتك واحصد الدنانير!',
      summaryText: 'معركة الجمعة',
      scheduledDate: target,
      payload: AppRoutes.guilds,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  static Future<bool> _scheduleZonedSlot({
    required int id,
    required String channelId,
    required String channelName,
    required String channelDescription,
    required Importance importance,
    required String title,
    required String body,
    required String summaryText,
    required tz.TZDateTime scheduledDate,
    required String payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    try {
      if (zonedScheduleOverride != null) {
        await zonedScheduleOverride!(
          id: id,
          channelId: channelId,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          payload: payload,
          matchDateTimeComponents: matchDateTimeComponents,
        );
        return true;
      }

      await _notifications.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        NotificationDetails(
          android: _buildAndroidDetails(
            channelId: channelId,
            channelName: channelName,
            channelDescription: channelDescription,
            importance: importance,
            title: title,
            body: body,
            summaryText: summaryText,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule slot ($id) error: $e');
      return false;
    }
  }

  static tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.from(_nowLocal(), tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduledDate.isAfter(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  static Future<void> cancelAllNotifications() async {
    if (cancelAllOverride != null) {
      await cancelAllOverride!();
    } else {
      await _notifications.cancelAll();
    }
    await SharedPrefsService.setDailyNotificationsScheduled(false);
  }

  static Future<bool> showTestNotification() async {
    try {
      if (!_isInitialized) {
        await _initInternal(requestPermission: false, runSchedule: false);
      }
      final granted = await ensurePermissionsGranted();
      if (!granted) return false;

      final quote = NotificationContentCatalog.salafQuoteFor(
        _nowLocal(),
        loadedQuotes: QuoteService.instance.allQuotes,
      );
      await _notifications.show(
        999,
        quote.title,
        quote.body,
        NotificationDetails(
          android: _buildAndroidDetails(
            channelId: azkarChannelId,
            channelName: azkarChannelName,
            channelDescription: azkarChannelDescription,
            importance: Importance.max,
            title: quote.title,
            body: quote.body,
            summaryText: 'اختبار فوري',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: AppRoutes.home,
      );
      return true;
    } catch (e) {
      debugPrint('Test notification failed: $e');
      return false;
    }
  }

  /// Schedules a genuine background AlarmManager test notification (`ID 998`)
  /// after [delay] so players/QA can close the app and confirm real background
  /// BroadcastReceiver + Gson deserialization delivery on their device.
  static Future<bool> scheduleDelayedTestNotification({
    Duration delay = const Duration(seconds: 15),
  }) async {
    try {
      if (!_isInitialized && zonedScheduleOverride == null) {
        await _initInternal(requestPermission: false, runSchedule: false);
      }
      final granted = await ensurePermissionsGranted();
      if (!granted) return false;

      try {
        tz_data.initializeTimeZones();
      } catch (_) {
        // Already initialized
      }
      await _refreshLocalTimeZone();

      final target = tz.TZDateTime.from(_nowLocal(), tz.local).add(delay);
      const title = '☀️ اختبار جدولة الأذكار بالخلفية نجح ✅';
      const body =
          'وصل هذا الإشعار عبر مُجدوِل أندرويد بنجاح — أذكار الصباح والمساء ومقولات السلف وتذكيرات العودة مفعّلة بتوقيتك المحلي!';
      return _scheduleZonedSlot(
        id: 998,
        channelId: azkarChannelId,
        channelName: azkarChannelName,
        channelDescription: azkarChannelDescription,
        importance: Importance.max,
        title: title,
        body: body,
        summaryText: 'اختبار الجدولة',
        scheduledDate: target,
        payload: AppRoutes.library,
      );
    } catch (e) {
      debugPrint('Delayed test notification failed: $e');
      return false;
    }
  }
}
