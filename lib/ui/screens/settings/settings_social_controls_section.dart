import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/app_routes.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/services/app_control_service.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/friends_and_dm_service.dart';
import '../../widgets/top_notification.dart';
import 'settings_tiles.dart';

/// Settings controls for Friendships & Private Chat opt-out privacy switch (v1.4.0).
class SettingsSocialControlsSection extends StatelessWidget {
  const SettingsSocialControlsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return ListenableBuilder(
      listenable: AppControlService.instance,
      builder: (context, _) {
        final control = AppControlService.instance;
        final friendsOn = control.isFeatureEnabled('friendships');
        final dmOn = control.isFeatureEnabled('private_chat');
        if (!friendsOn && !dmOn) return const SizedBox.shrink();

        final loggedIn = AuthService().isLoggedIn;
        final allowDm = control
            .playerPermissionsNotifier.value.allowPrivateMessagesFromFriends;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            SettingsActionTile(
              icon: Icons.people_alt_rounded,
              title: 'الأصدقاء والمحادثات الخاصة 👥',
              subtitle: 'إدارة قائمة الأصدقاء، الطلبات، المحظورين والمراسلة',
              color: accent,
              onTap: () {
                unawaited(SoundService().playClick());
                unawaited(HapticService.instance.tap());
                Navigator.pushNamed(context, AppRoutes.friendsHub);
              },
            ),
            if (loggedIn && dmOn) ...[
              const SizedBox(height: 8),
              SettingsSwitchTile(
                icon: Icons.mark_chat_read_rounded,
                title: 'استقبال الرسائل الخاصة من الأصدقاء 💬',
                subtitle: allowDm
                    ? 'يمكن لأصدقائك المتبادلين مراسلتك داخل التطبيق'
                    : 'مغلق — لن يستطيع أي صديق إرسال رسائل خاصة إليك',
                value: allowDm,
                onChanged: (val) async {
                  unawaited(HapticService.instance.tap());
                  final err = await FriendsAndDmService.instance
                      .setAllowPrivateMessagesPreference(val);
                  if (!context.mounted) return;
                  if (err != null) {
                    TopNotification.showError(context, err);
                  } else {
                    TopNotification.showSuccess(
                      context,
                      val
                          ? 'تم تفعيل استقبال الرسائل الخاصة من الأصدقاء ✅'
                          : 'تم إغلاق الرسائل الخاصة من الأصدقاء 🔒',
                    );
                  }
                },
              ),
            ],
          ],
        );
      },
    );
  }
}
