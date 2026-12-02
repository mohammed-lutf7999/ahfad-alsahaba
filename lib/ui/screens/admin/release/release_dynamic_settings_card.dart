import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../widgets/admin_ui_kit.dart';

/// Controls dynamic operational limits (`dm_ttl_days`, `dm_report_freeze_days`,
/// `dm_rate_limit_seconds`, `dm_max_chars`, `max_friends_limit`) & pinned Diwan notice.
class ReleaseDynamicSettingsCard extends StatelessWidget {
  final TextEditingController dmTtlCtrl;
  final TextEditingController dmFreezeCtrl;
  final TextEditingController dmRateCtrl;
  final TextEditingController dmMaxCharsCtrl;
  final TextEditingController maxFriendsCtrl;
  final TextEditingController pinnedNoticeCtrl;
  final bool isSaving;
  final VoidCallback onSaveDynamicSettings;

  const ReleaseDynamicSettingsCard({
    super.key,
    required this.dmTtlCtrl,
    required this.dmFreezeCtrl,
    required this.dmRateCtrl,
    required this.dmMaxCharsCtrl,
    required this.maxFriendsCtrl,
    required this.pinnedNoticeCtrl,
    required this.isSaving,
    required this.onSaveDynamicSettings,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return AdminSectionCard(
      title: 'الحدود التشغيلية وإعلان الديوان المثبّت ⚙️',
      icon: Icons.settings_suggest_rounded,
      accentColor: const Color(0xFF10B981),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AdminTextField(
                  controller: dmTtlCtrl,
                  label: 'حفظ الخاص (أيام)',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AdminTextField(
                  controller: dmFreezeCtrl,
                  label: 'حفظ البلاغ (أيام)',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AdminTextField(
                  controller: dmRateCtrl,
                  label: 'فاصل الإرسال (ث)',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AdminTextField(
                  controller: dmMaxCharsCtrl,
                  label: 'أقصى أحرف',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AdminTextField(
                  controller: maxFriendsCtrl,
                  label: 'سقف الأصدقاء',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AdminTextField(
            controller: pinnedNoticeCtrl,
            label: 'إعلان مثبّت في أعلى ديوان الأحفاد (اتركه فارغاً للإزالة)',
          ),
          const SizedBox(height: 12),
          AdminPrimaryButton(
            key: const Key('admin_save_dynamic_settings_btn'),
            label: 'حفظ الحدود التشغيلية والإعلان المثبّت',
            icon: Icons.bolt_rounded,
            backgroundColor: accent,
            isLoading: isSaving,
            onPressed: onSaveDynamicSettings,
          ),
        ],
      ),
    );
  }
}
