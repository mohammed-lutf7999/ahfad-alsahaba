import 'package:flutter/material.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../widgets/avatar_selector.dart';

class LegacyMultiplayerFinishedView extends StatelessWidget {
  final int score;
  final int correctAnswers;

  const LegacyMultiplayerFinishedView({
    super.key,
    required this.score,
    required this.correctAnswers,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return Scaffold(
      backgroundColor: customTheme.deepBackground,
      body: Container(
        decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '🎉 أنهيت التحدي!',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: customTheme.textLight,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: customTheme.borderAccent,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '$score نقطة',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$correctAnswers إجابة صحيحة',
                        style: TextStyle(color: customTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                CircularProgressIndicator(color: accent),
                const SizedBox(height: 16),
                Text(
                  'بانتظار انتهاء باقي اللاعبين لعرض الترتيب...',
                  style: TextStyle(color: customTheme.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LegacyMultiplayerHeader extends StatelessWidget {
  final List players;
  final String? localPlayerId;
  final int current;
  final int total;
  final VoidCallback onConfirmExit;

  const LegacyMultiplayerHeader({
    super.key,
    required this.players,
    required this.localPlayerId,
    required this.current,
    required this.total,
    required this.onConfirmExit,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return Container(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.logout_rounded, color: Colors.white70),
                onPressed: onConfirmExit,
                tooltip: 'انسحاب',
              ),
              Text(
                'السؤال $current من $total',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: players.map((player) {
                final isLocal = player.id == localPlayerId;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: (isLocal ? accent : Colors.white)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (isLocal ? accent : Colors.white)
                          .withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ProfileAvatar(avatarIndex: player.avatarIndex, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        '${player.score}',
                        style: TextStyle(
                          color: isLocal ? accent : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class LegacyMultiplayerTimer extends StatelessWidget {
  final int timeLeft;
  final AnimationController timerController;

  const LegacyMultiplayerTimer({
    super.key,
    required this.timeLeft,
    required this.timerController,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    final color = timeLeft <= 5 ? const Color(0xFFF87171) : accent;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_rounded, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                '$timeLeft',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: timerController,
            builder: (context, _) => LinearProgressIndicator(
              value: 1 - timerController.value,
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }
}

class LegacyMultiplayerQuestionCard extends StatelessWidget {
  final String text;

  const LegacyMultiplayerQuestionCard({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            customTheme.surfaceElevated.withValues(alpha: 0.92),
            customTheme.surfaceCard.withValues(alpha: 0.92),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: customTheme.borderAccent),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: customTheme.textLight,
          fontSize: 18,
          height: 1.6,
          fontFamily: 'Cairo',
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class LegacyMultiplayerOptionButton extends StatelessWidget {
  final int index;
  final String text;
  final int correctIndex;
  final int selectedAnswer;
  final bool isAnswered;
  final VoidCallback onSelect;

  const LegacyMultiplayerOptionButton({
    super.key,
    required this.index,
    required this.text,
    required this.correctIndex,
    required this.selectedAnswer,
    required this.isAnswered,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final isSelected = selectedAnswer == index;
    final isCorrect = index == correctIndex;

    Color bgColor;
    Color borderColor;
    IconData? icon;

    if (isAnswered) {
      if (isCorrect) {
        bgColor = const Color(0xFF10B981).withValues(alpha: 0.22);
        borderColor = const Color(0xFF4ADE80);
        icon = Icons.check_circle_rounded;
      } else if (isSelected && !isCorrect) {
        bgColor = const Color(0xFFEF4444).withValues(alpha: 0.22);
        borderColor = const Color(0xFFF87171);
        icon = Icons.cancel_rounded;
      } else {
        bgColor = customTheme.surfaceCard.withValues(alpha: 0.6);
        borderColor = customTheme.borderSubtle;
      }
    } else {
      bgColor = isSelected
          ? accent.withValues(alpha: 0.22)
          : customTheme.surfaceElevated.withValues(alpha: 0.8);
      borderColor = isSelected ? accent : customTheme.borderSubtle;
    }

    return GestureDetector(
      onTap: isAnswered ? null : onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: borderColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: icon != null
                    ? Icon(icon, color: borderColor, size: 20)
                    : Text(
                        String.fromCharCode(65 + index),
                        style: TextStyle(
                          color: isSelected ? accent : customTheme.textLight,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: isAnswered && isCorrect
                      ? const Color(0xFF4ADE80)
                      : (isAnswered && isSelected && !isCorrect
                          ? const Color(0xFFF87171)
                          : customTheme.textLight),
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
