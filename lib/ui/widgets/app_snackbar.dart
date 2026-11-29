import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/theme/app_custom_theme.dart';

/// Unified, `mounted`-safe royal SnackBar utility avoiding duplicated
/// `ScaffoldMessenger.of(context).showSnackBar(...)` boilerplate.
class AppSnackBar {
  AppSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    Color? backgroundColor,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!context.mounted) return;
    final customTheme = AppCustomTheme.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: customTheme.sovereignAccent, size: 18),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  textAlign: icon != null ? TextAlign.right : TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: backgroundColor ?? customTheme.surfaceCard,
          behavior: SnackBarBehavior.floating,
          duration: duration,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: customTheme.borderAccent, width: 1.2),
          ),
        ),
      );
  }

  static void success(BuildContext context, String message) => show(
        context,
        message,
        backgroundColor: AppTheme.successColor,
        icon: Icons.check_circle_rounded,
      );

  static void error(BuildContext context, String message) => show(
        context,
        message,
        backgroundColor: AppTheme.errorColor,
        icon: Icons.error_outline_rounded,
      );

  static void info(BuildContext context, String message) => show(
        context,
        message,
        backgroundColor: AppCustomTheme.of(context).surfaceCard,
        icon: Icons.info_outline_rounded,
      );
}
