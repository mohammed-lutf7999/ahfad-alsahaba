import 'package:flutter/material.dart';

import '../../../core/theme/app_custom_theme.dart';

/// Prominent Google Play Opt-In disclosure dialog shown before opening Android
/// system «Display over other apps» permission settings.
Future<bool?> showFloatingZikrDisclosureDialog(BuildContext context) {
  final theme = AppCustomTheme.of(context);
  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: theme.surfaceCard.withValues(alpha: 1.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: theme.sovereignAccent.withValues(alpha: 0.55)),
        ),
        title: Text(
          'تفعيل كبسولة الذكر العائمة ✨',
          style: TextStyle(
            fontFamily: 'Cairo',
            color: theme.sovereignAccent,
            fontWeight: FontWeight.w900,
            fontSize: 17,
          ),
        ),
        content: const Text(
          'تعمل هذه الميزة الاختيارية بإظهار كبسولة ذكر أو مقولة من السلف الصالح تنبثق بلطف من يمين الشاشة لمدة 6 ثوانٍ فقط ثم تختفي تلقائياً حتى والتطبيق مغلق — بدون أي إعلانات، وبدون استنزاف البطارية، ويمكنك إيقافها في أي وقت.\n\n'
          'سيتم نقلك الآن لإعدادات أندرويد لتفعيل «الظهور فوق التطبيقات الأخرى» لتطبيق «معركة أحفاد الصحابة».',
          style: TextStyle(
            fontFamily: 'Cairo',
            color: Colors.white,
            fontSize: 13.5,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.sovereignAccent,
              foregroundColor: theme.onAccent,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            ),
            child: const Text(
              'فتح إعداد الإذن',
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Compact toggle card used inside [FloatingZikrSettingsSheet].
class FloatingZikrToggleCard extends StatelessWidget {
  final Key switchKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const FloatingZikrToggleCard({
    super.key,
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppCustomTheme.of(context);
    final accent = theme.sovereignAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: theme.textMuted,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            key: switchKey,
            value: value,
            activeTrackColor: accent.withValues(alpha: 0.55),
            thumbColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? accent
                  : Colors.white70,
            ),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
