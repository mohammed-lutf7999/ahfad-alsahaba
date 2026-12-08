import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/conquest/conquest_models.dart';

/// Bespoke Illuminated Al-Idrisi Vector Cartography painter for the
/// 10-Region Grand Islamic Atlas (Al-Andalus & Maghreb -> Hijaz & Levant ->
/// Iraq, Persia, Samarkand, Sindh & Constantinople).
///
/// Renders crisply at any zoom factor (`1.0x..2.8x`) with zero raster blur and
/// harmonizes organically with all 4 `AppCustomTheme` palettes.
class AtlasWorldMapPainter extends CustomPainter {
  final AppCustomTheme customTheme;
  final List<ConquestChapter> chapters;
  final Set<int> unlockedChapterIds;
  final double pulsePhase;

  const AtlasWorldMapPainter({
    required this.customTheme,
    required this.chapters,
    required this.unlockedChapterIds,
    required this.pulsePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintOceanBackdrop(canvas, size);
    _paintRhumbLines(canvas, size);
    _paintLandmasses(canvas, size);
    _paintRivers(canvas, size);
    _paintMountainRanges(canvas, size);
    _paintCaravanRoutes(canvas, size);
    _paintCompassRose(canvas, Offset(size.width * 0.11, size.height * 0.84), 34);
    _paintManuscriptBorder(canvas, size);
  }

  void _paintOceanBackdrop(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final seaDeep = Color.lerp(
      const Color(0xFF0B3A4A),
      customTheme.deepBackground,
      0.38,
    )!;
    final seaMid = Color.lerp(
      const Color(0xFF155E75),
      customTheme.surfaceCard,
      0.24,
    )!;
    final seaGlow = Color.lerp(
      const Color(0xFF1F7A8C),
      customTheme.sovereignAccent,
      0.10,
    )!;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.05, -0.05),
          radius: 0.95,
          colors: [seaGlow, seaMid, seaDeep],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
  }

  void _paintRhumbLines(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = customTheme.sovereignAccent.withValues(alpha: 0.10)
      ..strokeWidth = 0.7;

    // Subtle longitude & latitude cartographic grid
    for (var i = 1; i <= 5; i++) {
      final y = size.height * (i / 6.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    for (var i = 1; i <= 7; i++) {
      final x = size.width * (i / 8.0);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }

    // Radiating medieval portolan rhumb lines from compass center
    final origin = Offset(size.width * 0.11, size.height * 0.84);
    for (var a = 0; a < 16; a++) {
      final rad = (a * math.pi) / 8.0;
      canvas.drawLine(
        origin,
        Offset(
          origin.dx + math.cos(rad) * size.width * 1.15,
          origin.dy + math.sin(rad) * size.width * 1.15,
        ),
        linePaint,
      );
    }
  }

  Path _poly(Size s, List<(double, double)> pts) {
    final p = Path();
    if (pts.isEmpty) return p;
    p.moveTo(pts.first.$1 * s.width, pts.first.$2 * s.height);
    for (var i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].$1 * s.width, pts[i].$2 * s.height);
    }
    p.close();
    return p;
  }

  void _paintLandmasses(Canvas canvas, Size size) {
    final landLight = Color.lerp(
      const Color(0xFFEBD3A7),
      customTheme.readingSurface,
      0.22,
    )!;
    final landWarm = Color.lerp(
      const Color(0xFFD2A86C),
      customTheme.sovereignAccent,
      0.16,
    )!;
    final landShadow = const Color(0xFF7C562B);

    final coastHaloPaint = Paint()
      ..color = const Color(0xFF67E8F9).withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.0
      ..strokeJoin = StrokeJoin.round;

    final landFillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [landLight, landWarm, const Color(0xFFC49253)],
      ).createShader(Offset.zero & size);

    final coastStrokePaint = Paint()
      ..color = landShadow.withValues(alpha: 0.88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;

    // 1. Iberia (Al-Andalus) & Southern Europe Rim
    final iberia = _poly(size, [
      (0.06, 0.23), (0.19, 0.21), (0.24, 0.28), (0.19, 0.39),
      (0.11, 0.42), (0.06, 0.36),
    ]);

    // 2. North Africa (Maghreb, Kairouan, Egypt & Nile Delta)
    final northAfrica = _poly(size, [
      (0.04, 0.46), (0.14, 0.45), (0.26, 0.43), (0.31, 0.48),
      (0.38, 0.50), (0.43, 0.51), (0.45, 0.59), (0.49, 0.78),
      (0.42, 0.94), (0.04, 0.94),
    ]);

    // 3. Anatolia, Constantinople, Levant, Arabia, Iraq, Persia, Transoxiana & Sindh
    final eurasiaArabia = _poly(size, [
      (0.32, 0.16), (0.45, 0.15), (0.56, 0.18), (0.68, 0.16),
      (0.95, 0.17), (0.97, 0.42), (0.95, 0.72), (0.86, 0.83),
      (0.79, 0.68), (0.72, 0.65), (0.65, 0.62), (0.60, 0.68),
      (0.66, 0.80), (0.57, 0.91), (0.49, 0.83), (0.45, 0.63),
      (0.44, 0.54), (0.45, 0.44), (0.43, 0.36), (0.35, 0.31),
      (0.37, 0.25),
    ]);

    // 4. Sicily / Mediterranean Islands accents
    final sicily = _poly(size, [
      (0.27, 0.36), (0.31, 0.35), (0.30, 0.39), (0.26, 0.38),
    ]);

    for (final land in [iberia, northAfrica, eurasiaArabia, sicily]) {
      canvas.drawPath(land, coastHaloPaint);
      canvas.drawPath(land, landFillPaint);
      canvas.drawPath(land, coastStrokePaint);
    }
  }

  void _paintRivers(Canvas canvas, Size size) {
    final riverPaint = Paint()
      ..color = const Color(0xFF0E7490).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    void drawRiver(List<(double, double)> pts) {
      final path = Path()
        ..moveTo(pts.first.$1 * size.width, pts.first.$2 * size.height);
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].$1 * size.width, pts[i].$2 * size.height);
      }
      canvas.drawPath(path, riverPaint);
    }

    // Nile River
    drawRiver([(0.39, 0.51), (0.40, 0.62), (0.39, 0.76), (0.38, 0.90)]);
    // Euphrates & Tigris (Iraq / Baghdad)
    drawRiver([(0.53, 0.34), (0.58, 0.44), (0.63, 0.54), (0.65, 0.61)]);
    drawRiver([(0.57, 0.33), (0.61, 0.43), (0.64, 0.53), (0.65, 0.61)]);
    // Amu Darya / Jayhun (Transoxiana)
    drawRiver([(0.74, 0.25), (0.80, 0.31), (0.87, 0.37)]);
    // Indus / Mihran (Sindh)
    drawRiver([(0.88, 0.46), (0.86, 0.58), (0.83, 0.72)]);
  }

  void _paintMountainRanges(Canvas canvas, Size size) {
    final peakPaint = Paint()
      ..color = const Color(0xFF6B4423).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void drawPeaks(List<(double, double)> peaks) {
      for (final (px, py) in peaks) {
        final cx = px * size.width;
        final cy = py * size.height;
        final p = Path()
          ..moveTo(cx - 7, cy + 5)
          ..lineTo(cx, cy - 5)
          ..lineTo(cx + 7, cy + 5);
        canvas.drawPath(p, peakPaint);
      }
    }

    // Atlas, Zagros, Pamir & Hijaz ridges
    drawPeaks([
      (0.16, 0.52), (0.20, 0.51), (0.24, 0.52),
      (0.68, 0.46), (0.71, 0.50), (0.74, 0.54),
      (0.86, 0.27), (0.90, 0.30), (0.88, 0.35),
      (0.49, 0.66), (0.52, 0.76), (0.47, 0.32),
    ]);
  }

  void _paintCaravanRoutes(Canvas canvas, Size size) {
    if (chapters.length < 2) return;
    final sorted = List<ConquestChapter>.from(chapters)
      ..sort((a, b) => a.id.compareTo(b.id));

    for (var i = 0; i < sorted.length - 1; i++) {
      final from = sorted[i];
      final to = sorted[i + 1];
      final p1 = Offset(
        from.atlasPosition.dx * size.width,
        from.atlasPosition.dy * size.height,
      );
      final p2 = Offset(
        to.atlasPosition.dx * size.width,
        to.atlasPosition.dy * size.height,
      );

      final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2 - 22);
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, p2.dx, p2.dy);

      final routeUnlocked = unlockedChapterIds.contains(to.id);
      if (routeUnlocked) {
        canvas.drawPath(
          path,
          Paint()
            ..color = customTheme.sovereignAccent.withValues(
              alpha: 0.25 + 0.18 * math.sin(pulsePhase * math.pi * 2),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6.5
            ..strokeCap = StrokeCap.round,
        );
      }

      // Dashed silk-road curve
      final dashPaint = Paint()
        ..color = routeUnlocked
            ? const Color(0xFFFFE57F)
            : const Color(0xFF475569).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = routeUnlocked ? 2.4 : 1.7
        ..strokeCap = StrokeCap.round;

      for (final metric in path.computeMetrics()) {
        var dist = 0.0;
        while (dist < metric.length) {
          final next = (dist + 8.0).clamp(0.0, metric.length);
          canvas.drawPath(metric.extractPath(dist, next), dashPaint);
          dist += 14.0;
        }
      }
    }
  }

  void _paintCompassRose(Canvas canvas, Offset center, double radius) {
    final ringPaint = Paint()
      ..color = customTheme.sovereignAccent.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, radius, ringPaint);
    canvas.drawCircle(center, radius * 0.72, ringPaint);

    final starPaint = Paint()
      ..color = customTheme.sovereignAccent.withValues(alpha: 0.78)
      ..style = PaintingStyle.fill;
    for (var i = 0; i < 8; i++) {
      final angle = i * (math.pi / 4.0);
      final isCardinal = i.isEven;
      final tipLen = isCardinal ? radius * 1.1 : radius * 0.72;
      final sideAngle = angle + math.pi / 8.0;
      final p = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(sideAngle - 0.18) * (radius * 0.26),
          center.dy + math.sin(sideAngle - 0.18) * (radius * 0.26),
        )
        ..lineTo(
          center.dx + math.cos(angle) * tipLen,
          center.dy + math.sin(angle) * tipLen,
        )
        ..close();
      canvas.drawPath(p, starPaint);
    }
    canvas.drawCircle(
      center,
      4.5,
      Paint()..color = const Color(0xFFFFF8E1),
    );
  }

  void _paintManuscriptBorder(Canvas canvas, Size size) {
    final outer = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final inner = Rect.fromLTWH(14, 14, size.width - 28, size.height - 28);
    canvas.drawRect(
      outer,
      Paint()
        ..color = customTheme.sovereignAccent.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawRect(
      inner,
      Paint()
        ..color = customTheme.sovereignAccent.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant AtlasWorldMapPainter oldDelegate) {
    return oldDelegate.pulsePhase != pulsePhase ||
        oldDelegate.customTheme != customTheme ||
        oldDelegate.unlockedChapterIds.length != unlockedChapterIds.length;
  }
}
