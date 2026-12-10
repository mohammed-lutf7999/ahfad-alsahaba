import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/local/shared_prefs_service.dart';
import '../../../data/services/floating_zikr_service.dart';
import '../../../data/services/notification_service.dart';
import '../../../data/services/quote_service.dart';
import '../../widgets/in_app_zikr_capsule.dart';
import 'floating_zikr_sheet_widgets.dart';

/// Dedicated 100%-opaque Royal Modal Bottom Sheet for managing:
/// 1. Opt-In Right-Edge Floating Zikr Capsule (Android 8..16 — works when closed).
/// 2. Serene In-App Right-Edge Zikr Capsule (Android + iOS, zero permissions).
/// 3. Rich Local-Timezone Daily Notifications (Azkar, Salaf Quotes, Daily Challenge).
class FloatingZikrSettingsSheet extends StatefulWidget {
  const FloatingZikrSettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => const FloatingZikrSettingsSheet(),
    );
  }

  @override
  State<FloatingZikrSettingsSheet> createState() =>
      _FloatingZikrSettingsSheetState();
}

class _FloatingZikrSettingsSheetState extends State<FloatingZikrSettingsSheet>
    with WidgetsBindingObserver {
  bool _systemOverlayEnabled = false;
  bool _hasOverlayPermission = false;
  bool _awaitingOverlayPermissionReturn = false;
  int _intervalMinutes = 60;
  bool _inAppCapsuleEnabled = true;
  bool _dailyNotificationsEnabled = true;
  NotificationHealthSnapshot? _notifHealth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOverlayPermissionAfterReturn());
      unawaited(_refreshNotificationHealth(rescheduleIfEnabled: true));
    }
  }

  Future<void> _loadState() async {
    final enabled = SharedPrefsService.getFloatingZikrEnabled();
    final interval = SharedPrefsService.getFloatingZikrIntervalMinutes();
    final inApp = SharedPrefsService.getInAppZikrCapsuleEnabled();
    final dailyNotifs = SharedPrefsService.getDailyNotificationsEnabled();
    final results = await Future.wait<Object?>([
      FloatingZikrService.instance.canDrawSystemOverlay(),
      NotificationService.getNotificationHealth(),
    ]);
    final granted = results[0] == true;
    final health = results[1] as NotificationHealthSnapshot?;
    if (!mounted) return;
    setState(() {
      _systemOverlayEnabled = enabled && granted;
      _hasOverlayPermission = granted;
      _intervalMinutes = interval;
      _inAppCapsuleEnabled = inApp;
      _dailyNotificationsEnabled = dailyNotifs;
      _notifHealth = health;
    });
  }

  Future<void> _refreshNotificationHealth({bool rescheduleIfEnabled = false}) async {
    if (rescheduleIfEnabled && _dailyNotificationsEnabled) {
      await NotificationService.scheduleDailyNotifications();
    }
    final health = await NotificationService.getNotificationHealth();
    if (mounted) setState(() => _notifHealth = health);
  }

  Future<void> _refreshOverlayPermissionAfterReturn() async {
    final wasAwaiting = _awaitingOverlayPermissionReturn;
    _awaitingOverlayPermissionReturn = false;
    final granted = await FloatingZikrService.instance.canDrawSystemOverlay();
    if (!mounted) return;
    if (!granted && _systemOverlayEnabled) {
      await FloatingZikrService.instance.syncSystemOverlaySchedule(
        enabled: false,
        intervalMinutes: _intervalMinutes,
      );
      if (mounted) {
        setState(() {
          _hasOverlayPermission = false;
          _systemOverlayEnabled = false;
        });
      }
      return;
    }
    setState(() => _hasOverlayPermission = granted);
    // Only auto-enable if the user explicitly initiated the permission flow
    if (wasAwaiting && granted && !_systemOverlayEnabled) {
      await _syncQuotesIfLoaded();
      final scheduled = await FloatingZikrService.instance
          .syncSystemOverlaySchedule(
        enabled: true,
        intervalMinutes: _intervalMinutes,
      );
      if (mounted) setState(() => _systemOverlayEnabled = scheduled || granted);
    }
  }

  Future<void> _syncQuotesIfLoaded() async {
    final all = QuoteService.instance.allQuotes;
    if (all.isNotEmpty) {
      await FloatingZikrService.instance.syncQuotesIntoOverlayPool(all);
    }
  }

  Future<void> _toggleSystemOverlay(bool value) async {
    unawaited(HapticService.instance.tap());
    if (!value) {
      await FloatingZikrService.instance.syncSystemOverlaySchedule(
        enabled: false,
        intervalMinutes: _intervalMinutes,
      );
      if (mounted) setState(() => _systemOverlayEnabled = false);
      return;
    }

    final granted = await FloatingZikrService.instance.canDrawSystemOverlay();
    if (!granted) {
      if (!mounted) return;
      final proceed = await showFloatingZikrDisclosureDialog(context);
      if (proceed != true) return;
      _awaitingOverlayPermissionReturn = true;
      await FloatingZikrService.instance.openSystemOverlaySettings();
      return;
    }

    await _syncQuotesIfLoaded();
    await FloatingZikrService.instance.syncSystemOverlaySchedule(
      enabled: true,
      intervalMinutes: _intervalMinutes,
    );
    if (mounted) {
      setState(() {
        _hasOverlayPermission = true;
        _systemOverlayEnabled = true;
      });
    }
  }

  Future<void> _previewNow() async {
    unawaited(HapticService.instance.tap());
    await _syncQuotesIfLoaded();
    if (_hasOverlayPermission &&
        FloatingZikrService.instance.isAndroidOverlaySupported) {
      final shown = await FloatingZikrService.instance.previewSystemOverlay();
      if (shown) return;
    }
    if (!mounted) return;
    InAppZikrCapsule.show(context);
  }

  Future<void> _testNotificationNow() async {
    unawaited(HapticService.instance.tap());
    final sent = await NotificationService.showTestNotification();
    await _refreshNotificationHealth();
    if (!mounted) return;
    _showNotice(
      sent
          ? 'تم إرسال إشعار تجريبي إلى شريط الإشعارات ✅'
          : 'يرجى تفعيل إذن الإشعارات للتطبيق من إعدادات الهاتف 🔔',
    );
  }

  Future<void> _testDelayedNotification() async {
    unawaited(HapticService.instance.tap());
    final scheduled = await NotificationService.scheduleDelayedTestNotification();
    await _refreshNotificationHealth();
    if (!mounted) return;
    _showNotice(
      scheduled
          ? 'تمت جدولة إشعار بعد 15 ثانية ⏱️ يمكنك إغلاق التطبيق ومشاهدته يصل على الشريط العلوي!'
          : 'يرجى تفعيل إذن الإشعارات للتطبيق أولاً 🔔',
    );
  }

  void _showNotice(String msg) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg, style: const TextStyle(fontFamily: 'Cairo'))),
      );
  }

  String _intervalLabel(int m) =>
      m == 30 ? 'كل 30 د' : m == 60 ? 'كل ساعة' : m == 120 ? 'كل ساعتين' : 'كل 3 ساعات';

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;
    final isAndroid = FloatingZikrService.instance.isAndroidOverlaySupported;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: theme.surfaceCard.withValues(alpha: 1.0),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            color: theme.surfaceCard.withValues(alpha: 1.0),
            border: Border(
              top: BorderSide(color: accent.withValues(alpha: 0.55), width: 1.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'كبسولة الأذكار والإشعارات الذكية ✨',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: accent,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (isAndroid) ...[
                    FloatingZikrToggleCard(
                      switchKey: const ValueKey('floating_zikr_overlay_switch'),
                      icon: Icons.auto_awesome_motion_rounded,
                      title: 'الكبسولة العائمة من يمين الشاشة (والتطبيق مغلق)',
                      subtitle: _hasOverlayPermission
                          ? 'الإذن مفعّل ✓ • تنبثق بلطف لـ 6 ثوانٍ دون إعاقة الشاشة'
                          : 'اختيارية • تتطلب إذن «الظهور فوق التطبيقات» في أندرويد',
                      value: _systemOverlayEnabled,
                      onChanged: _toggleSystemOverlay,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'معدل ظهور الكبسولة العائمة:',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: theme.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: FloatingZikrService.allowedIntervalsMinutes
                          .map((mins) {
                        final selected = _intervalMinutes == mins;
                        return ChoiceChip(
                          label: Text(
                            _intervalLabel(mins),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w700,
                              color: selected ? theme.onAccent : Colors.white,
                            ),
                          ),
                          selected: selected,
                          selectedColor: accent,
                          backgroundColor: Colors.black.withValues(alpha: 0.3),
                          onSelected: (_) async {
                            setState(() => _intervalMinutes = mins);
                            await FloatingZikrService.instance
                                .syncSystemOverlaySchedule(
                              enabled: _systemOverlayEnabled,
                              intervalMinutes: mins,
                            );
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FloatingZikrToggleCard(
                    switchKey: const ValueKey('in_app_zikr_switch'),
                    icon: Icons.mark_chat_unread_rounded,
                    title: 'كبسولة الذكر المنبثقة داخل التطبيق',
                    subtitle: 'تعمل على جميع الأجهزة بدون أي أذونات إضافية',
                    value: _inAppCapsuleEnabled,
                    onChanged: (v) async {
                      setState(() => _inAppCapsuleEnabled = v);
                      await SharedPrefsService.setInAppZikrCapsuleEnabled(v);
                    },
                  ),
                  const SizedBox(height: 10),
                  FloatingZikrToggleCard(
                    switchKey: const ValueKey('daily_notifs_switch'),
                    icon: Icons.notifications_active_rounded,
                    title: 'الإشعارات اليومية الذكية (بالتوقيت المحلي)',
                    subtitle: 'أذكار الصباح والمساء، مقولات السلف، وتذكير العودة',
                    value: _dailyNotificationsEnabled,
                    onChanged: (v) async {
                      setState(() => _dailyNotificationsEnabled = v);
                      await SharedPrefsService.setDailyNotificationsEnabled(v);
                      if (v) {
                        await NotificationService.init(requestPermission: false);
                        final granted =
                            await NotificationService.ensurePermissionsGranted();
                        await NotificationService.scheduleDailyNotifications(
                          force: true,
                        );
                        await _refreshNotificationHealth();
                        if (!granted && mounted) {
                          _showNotice(
                            'يرجى السماح بإذن الإشعارات للتطبيق من إعدادات أندرويد لتصلك أذكار اليوم 🔔',
                          );
                        }
                      } else {
                        await NotificationService.cancelAllNotifications();
                        await _refreshNotificationHealth();
                      }
                    },
                  ),
                  if (_notifHealth != null) ...[
                    const SizedBox(height: 10),
                    NotificationHealthBanner(
                      health: _notifHealth!,
                      dailyEnabled: _dailyNotificationsEnabled,
                      onOpenSystemSettings: () => unawaited(
                        NotificationService.openAppNotificationSettings(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FloatingZikrActionButtons(
                    onPreviewCapsule: _previewNow,
                    onTestNotification: _testNotificationNow,
                    onTestDelayedNotification: _testDelayedNotification,
                  ),
                  if (isAndroid) ...[
                    const SizedBox(height: 10),
                    Text(
                      '💡 في هواتف شاومي (Xiaomi/MIUI) أو أوبو، إن لم تظهر الكبسولة عند إغلاق التطبيق يُرجى السماح بخيار «النوافذ المنبثقة في الخلفية» من معلومات التطبيق.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: theme.textMuted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
