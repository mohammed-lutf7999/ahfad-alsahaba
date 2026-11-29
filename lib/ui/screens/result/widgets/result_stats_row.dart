import 'package:flutter/material.dart';
import '../../../../core/theme/app_custom_theme.dart';

/// شريط تفصيلي لإحصائيات الإجابات (صحيحة / النقاط / خاطئة)
class ResultStatsRow extends StatelessWidget {
  final int correctAnswers;
  final int totalQuestions;
  final int totalScore;
  final bool isSmall;

  const ResultStatsRow({
    super.key,
    required this.correctAnswers,
    required this.totalQuestions,
    required this.totalScore,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final wrongAnswers = totalQuestions - correctAnswers;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildStatItem(
          '$correctAnswers',
          'صحيحة',
          Icons.check_circle_rounded,
          const Color(0xFF4ADE80),
          customTheme.textMuted,
          isSmall,
        ),
        Container(
          width: 1,
          height: isSmall ? 35 : 45,
          color: accent.withValues(alpha: 0.3),
        ),
        _buildStatItem(
          '$totalScore',
          'النقاط',
          Icons.stars_rounded,
          accent,
          customTheme.textMuted,
          isSmall,
        ),
        Container(
          width: 1,
          height: isSmall ? 35 : 45,
          color: accent.withValues(alpha: 0.3),
        ),
        _buildStatItem(
          '$wrongAnswers',
          'خاطئة',
          Icons.cancel_rounded,
          const Color(0xFFF87171),
          customTheme.textMuted,
          isSmall,
        ),
      ],
    );
  }

  Widget _buildStatItem(
    String value,
    String label,
    IconData icon,
    Color color,
    Color labelColor,
    bool isSmall,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: isSmall ? 20 : 24),
        SizedBox(height: isSmall ? 4 : 6),
        Text(
          value,
          style: TextStyle(
            fontSize: isSmall ? 18 : 22,
            fontWeight: FontWeight.bold,
            color: color,
            fontFamily: 'Cairo',
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: isSmall ? 11 : 12,
            color: labelColor,
            fontWeight: FontWeight.w600,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }
}
