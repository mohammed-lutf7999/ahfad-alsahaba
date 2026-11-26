import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../data/models/conquest/conquest_models.dart';
import '../conquest_shader_controller.dart';

/// Paints the smooth S-Curve dotted caravan route and translucent golden
/// conquest arrow connecting stages `1..10` inside a single chapter canvas.
class ConquestPathPainter extends CustomPainter {
  final List<ConquestStage> stages;
  final Map<int, int> starsByStage;
  final int activeStageNumber;
  final bool isChapterUnlocked;

  const ConquestPathPainter({
    required this.stages,
    required this.starsByStage,
    required this.activeStageNumber,
    required this.isChapterUnlocked,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (stages.length < 2) return;

    final points = stages
        .map((s) => Offset(s.x * size.width, s.y * size.height))
        .toList();

    _drawDirectionalConquestArrow(canvas, points);

    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final stageNum = stages[i].stageNumber;
      final isCompleted = (starsByStage[stageNum] ?? 0) >= 1;
      final isNextEdge =
          isChapterUnlocked && (stageNum + 1 == activeStageNumber);

      final control = Offset(
        (p0.dx + p1.dx) / 2 + (i.isEven ? 18.0 : -18.0),
        (p0.dy + p1.dy) / 2,
      );

      final segmentPath = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(control.dx, control.dy, p1.dx, p1.dy);

      // Soft warm shadow trail under the caravan stones
      final underPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(segmentPath, underPaint);

      // Dotted caravan stones along the quadratic Bezier curve
      final metrics = segmentPath.computeMetrics();
      for (final metric in metrics) {
        const step = 14.0;
        for (double dist = 10.0; dist < metric.length - 8.0; dist += step) {
          final tangent = metric.getTangentForOffset(dist);
          if (tangent == null) continue;
          final pos = tangent.position;

          if (isCompleted) {
            canvas.drawCircle(
              pos,
              4.2,
              Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.92),
            );
            canvas.drawCircle(
              pos,
              2.2,
              Paint()..color = const Color(0xFFFFF8E1),
            );
          } else if (isNextEdge) {
            canvas.drawCircle(
              pos,
              3.8,
              Paint()..color = const Color(0xFF4ADE80).withValues(alpha: 0.90),
            );
          } else {
            canvas.drawCircle(
              pos,
              3.2,
              Paint()..color = const Color(0xFFE6D5B8).withValues(alpha: 0.65),
            );
            canvas.drawCircle(
              pos,
              3.2,
              Paint()
                ..color = const Color(0xFF5D4037).withValues(alpha: 0.55)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.0,
            );
          }
        }
      }
    }
  }

  /// Draws a subtle, wide translucent royal gold-crimson conquest sweep arrow
  /// guiding the eye upward from Stage 1 toward Stage 10.
  void _drawDirectionalConquestArrow(Canvas canvas, List<Offset> points) {
    final start = points.first;
    final mid = points[points.length ~/ 2];
    final end = points.last;

    final sweepPath = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(mid.dx + 22, mid.dy, end.dx, end.dy + 26);

    final arrowColor = isChapterUnlocked
        ? const Color(0xFFC88A2E).withValues(alpha: 0.22)
        : const Color(0xFF8C7A6B).withValues(alpha: 0.14);

    canvas.drawPath(
      sweepPath,
      Paint()
        ..color = arrowColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..strokeCap = StrokeCap.round,
    );

    // Subtle arrowhead near Stage 10
    final angle = math.atan2(end.dy - mid.dy, end.dx - mid.dx);
    final tip = Offset(end.dx, end.dy + 12);
    const headLen = 28.0;
    final headPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - headLen * math.cos(angle - 0.55),
        tip.dy - headLen * math.sin(angle - 0.55),
      )
      ..lineTo(
        tip.dx - headLen * math.cos(angle + 0.55),
        tip.dy - headLen * math.sin(angle + 0.55),
      )
      ..close();

    canvas.drawPath(headPath, Paint()..color = arrowColor);
  }

  @override
  bool shouldRepaint(covariant ConquestPathPainter oldDelegate) {
    return oldDelegate.activeStageNumber != activeStageNumber ||
        oldDelegate.isChapterUnlocked != isChapterUnlocked ||
        oldDelegate.starsByStage != starsByStage;
  }
}

/// Renders atmospheric `water_shimmer.frag` & `day_night_grade.frag` shaders,
/// falling back cleanly to a lightweight `Canvas` gradient when shaders are
/// unavailable or reduced-motion accessibility is enabled.
class ConquestAtmosphereOverlay extends StatelessWidget {
  final ConquestShaderController shaderController;
  final double timeSeconds;
  final double nightFactor;
  final Offset lanternNormalized;

  const ConquestAtmosphereOverlay({
    super.key,
    required this.shaderController,
    required this.timeSeconds,
    required this.nightFactor,
    required this.lanternNormalized,
  });

  @override
  Widget build(BuildContext context) {
    final useShaders = shaderController.shouldRenderShaders(context);
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AtmospherePainter(
          waterProgram: useShaders ? shaderController.waterProgram : null,
          dayNightProgram: useShaders ? shaderController.dayNightProgram : null,
          timeSeconds: timeSeconds,
          nightFactor: nightFactor,
          lanternNormalized: lanternNormalized,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AtmospherePainter extends CustomPainter {
  final ui.FragmentProgram? waterProgram;
  final ui.FragmentProgram? dayNightProgram;
  final double timeSeconds;
  final double nightFactor;
  final Offset lanternNormalized;

  const _AtmospherePainter({
    required this.waterProgram,
    required this.dayNightProgram,
    required this.timeSeconds,
    required this.nightFactor,
    required this.lanternNormalized,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    if (waterProgram != null) {
      final shader = waterProgram!.fragmentShader();
      shader.setFloat(0, size.width);
      shader.setFloat(1, size.height);
      shader.setFloat(2, timeSeconds);
      shader.setFloat(3, 0.55);
      canvas.drawRect(rect, Paint()..shader = shader);
    }

    if (dayNightProgram != null && nightFactor > 0.02) {
      final shader = dayNightProgram!.fragmentShader();
      shader.setFloat(0, size.width);
      shader.setFloat(1, size.height);
      shader.setFloat(2, nightFactor);
      shader.setFloat(3, lanternNormalized.dx.clamp(0.0, 1.0));
      shader.setFloat(4, lanternNormalized.dy.clamp(0.0, 1.0));
      canvas.drawRect(rect, Paint()..shader = shader);
    } else if (nightFactor > 0.02) {
      // Graceful Canvas fallback: soft indigo dusk + warm lantern glow
      final tint = Color.lerp(
        Colors.transparent,
        const Color(0xFF0A1628).withValues(alpha: 0.34),
        nightFactor.clamp(0.0, 1.0),
      )!;
      canvas.drawRect(rect, Paint()..color = tint);

      final center = Offset(
        lanternNormalized.dx * size.width,
        lanternNormalized.dy * size.height,
      );
      final lanternPaint = Paint()
        ..shader = ui.Gradient.radial(
          center,
          size.width * 0.35,
          [
            const Color(0xFFFFD166).withValues(alpha: 0.20 * nightFactor),
            Colors.transparent,
          ],
        );
      canvas.drawRect(rect, lanternPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter oldDelegate) {
    return oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.nightFactor != nightFactor ||
        oldDelegate.lanternNormalized != lanternNormalized ||
        oldDelegate.waterProgram != waterProgram ||
        oldDelegate.dayNightProgram != dayNightProgram;
  }
}
