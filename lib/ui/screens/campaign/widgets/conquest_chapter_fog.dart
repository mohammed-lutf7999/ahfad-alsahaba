import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../data/models/conquest/conquest_models.dart';
import '../conquest_shader_controller.dart';

/// Renders the Andalusian chapter banner header (`icon_chapter_banner.webp`) and
/// the dynamic Fog of War veil (`fog_of_war.frag` with Canvas fallback) over
/// locked or `coming_soon` chapters, supporting the `2.5s` dispersal reveal.
class ConquestChapterBanner extends StatelessWidget {
  final ConquestChapter chapter;
  final int earnedStars;
  final bool isUnlocked;
  final bool isComingSoon;
  final int starsRemaining;

  const ConquestChapterBanner({
    super.key,
    required this.chapter,
    required this.earnedStars,
    required this.isUnlocked,
    required this.isComingSoon,
    required this.starsRemaining,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      constraints: const BoxConstraints(minHeight: 74),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/conquest/icon_chapter_banner.webp',
                fit: BoxFit.cover,
                cacheWidth: 640,
                errorBuilder: (_, __, ___) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0A2E22), Color(0xFF134E3A)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Container(
                color: const Color(0xFF071B15).withValues(alpha: 0.56),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _badge(
                        'الفصل ${chapter.id}',
                        const Color(0xFFD4AF37),
                        const Color(0xFF1C1304),
                      ),
                      _badge(
                        chapter.hijriSpan,
                        const Color(0xFF0F3D2E).withValues(alpha: 0.92),
                        const Color(0xFFFEF3C7),
                      ),
                      if (isComingSoon)
                        _badge(
                          'قريباً ⏳',
                          const Color(0xFF334155),
                          const Color(0xFFFDE68A),
                        )
                      else
                        _badge(
                          '$earnedStars/${chapter.maxStars} ⭐',
                          const Color(0xFF14532D).withValues(alpha: 0.92),
                          const Color(0xFFFFD700),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        chapter.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFFF8E1),
                        ),
                      ),
                    ),
                  ),
                  if (!isUnlocked && !isComingSoon) ...[
                    const SizedBox(height: 2),
                    Text(
                      starsRemaining > 0
                          ? '🔒 افتح المرحلة 10 من الفصل السابق واجمع $starsRemaining نجمة إضافية'
                          : '🔒 أكمل المعركة الفاصلة (10) في الفصل السابق للعبور',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFFDE68A),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.38),
          width: 0.8,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

/// Fog of War veil rendered over locked or `coming_soon` chapters.
///
/// Uses `fog_of_war.frag` inside a `RepaintBoundary` when shaders are active,
/// and degrades cleanly to a smooth warm-parchment `Canvas` mist overlay when
/// shaders fail or reduced-motion (`disableAnimations`) is enabled.
class ConquestChapterFog extends StatelessWidget {
  final ConquestShaderController shaderController;
  final double timeSeconds;

  /// `0.0` = dense locked fog, `1.0` = completely cleared.
  final double revealProgress;
  final bool isComingSoon;
  final String statusLabel;

  const ConquestChapterFog({
    super.key,
    required this.shaderController,
    required this.timeSeconds,
    required this.revealProgress,
    required this.isComingSoon,
    required this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (revealProgress >= 0.99) return const SizedBox.shrink();

    final useShaders = shaderController.shouldRenderShaders(context);
    final fogProgram = useShaders ? shaderController.fogProgram : null;

    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _FogVeilPainter(
                fogProgram: fogProgram,
                timeSeconds: timeSeconds,
                revealProgress: revealProgress,
              ),
              child: const SizedBox.expand(),
            ),
            if (revealProgress < 0.25)
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1F18).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.7),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isComingSoon
                            ? Icons.hourglass_bottom_rounded
                            : Icons.lock_outline_rounded,
                        color: const Color(0xFFFFD700),
                        size: 28,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        statusLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFF8E1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FogVeilPainter extends CustomPainter {
  final ui.FragmentProgram? fogProgram;
  final double timeSeconds;
  final double revealProgress;

  const _FogVeilPainter({
    required this.fogProgram,
    required this.timeSeconds,
    required this.revealProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (fogProgram != null) {
      final shader = fogProgram!.fragmentShader();
      shader.setFloat(0, size.width);
      shader.setFloat(1, size.height);
      shader.setFloat(2, timeSeconds);
      shader.setFloat(3, revealProgress.clamp(0.0, 1.0));
      canvas.drawRect(rect, Paint()..shader = shader);
      return;
    }

    // Graceful Canvas mist fallback (zero shader dependency)
    final opacity = (1.0 - revealProgress).clamp(0.0, 1.0) * 0.78;
    final gradient = ui.Gradient.linear(
      Offset.zero,
      Offset(0, size.height),
      [
        const Color(0xFFE7D8BC).withValues(alpha: opacity),
        const Color(0xFFCBB894).withValues(alpha: opacity * 0.92),
        const Color(0xFFE7D8BC).withValues(alpha: opacity),
      ],
      const [0.0, 0.5, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = gradient);
  }

  @override
  bool shouldRepaint(covariant _FogVeilPainter oldDelegate) {
    return oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.revealProgress != revealProgress ||
        oldDelegate.fogProgram != fogProgram;
  }
}
