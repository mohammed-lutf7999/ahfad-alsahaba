import 'package:flutter/material.dart';
import '../../core/theme/app_custom_theme.dart';
import 'dart:math' as math;

class QuestionCard extends StatefulWidget {
  final String questionText;
  final int questionNumber;
  final int totalQuestions;

  const QuestionCard({super.key, required this.questionText, required this.questionNumber, required this.totalQuestions});

  @override
  State<QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<QuestionCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: const Duration(seconds: 3), vsync: this)..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final secondary = customTheme.secondaryAccent;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                customTheme.surfaceElevated,
                customTheme.surfaceCard,
                customTheme.deepBackground,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Text(
                  widget.questionText,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold, height: 1.5),
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent.withAlpha(60)),
                  ),
                  child: Text(
                    'الجواب الصحيح هو..؟',
                    style: TextStyle(color: accent.withAlpha(235), fontSize: 12, fontWeight: FontWeight.normal),
                  ),
                ),
              ),
            ],
          ),
        ),
        builder: (context, child) {
          final angle = _controller.value * 2 * math.pi;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(2.5), // Border width
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent,
                  Color.lerp(accent, Colors.white, 0.3) ?? accent,
                  secondary,
                  accent,
                  Color.lerp(accent, Colors.white, 0.3) ?? accent,
                ],
                stops: [
                  0.0,
                  0.25 + 0.25 * math.sin(angle),
                  0.5,
                  0.75 + 0.25 * math.cos(angle),
                  1.0,
                ],
                transform: GradientRotation(angle),
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withAlpha(50 + (20 * math.sin(angle)).toInt()),
                  blurRadius: 15,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: child,
          );
        },
      ),
    );
  }
}
