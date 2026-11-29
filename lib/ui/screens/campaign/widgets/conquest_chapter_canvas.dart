import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../data/models/cms_models.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../../data/services/conquest/conquest_campaign_service.dart';
import '../conquest_shader_controller.dart';
import 'conquest_chapter_fog.dart';
import 'conquest_path_painter.dart';
import 'conquest_stage_node.dart';

/// Single 2.5D chapter canvas with isolated per-layer parallax (`ValueListenable`)
/// and tightly scoped `AnimatedBuilder`s (only animating atmosphere, locked fog,
/// and pulsing frontier/claimable-chest nodes — never rebuilding static biome
/// art, caravan paths, chapter banners, or idle stage nodes).
class ConquestChapterCanvas extends StatelessWidget {
  final ConquestChapter chapter;
  final double chapterHeight;
  final double nightFactor;
  final bool reduceMotion;
  final ValueListenable<Offset> tiltListenable;
  final Animation<double> ambientAnimation;
  final ConquestShaderController shaderController;
  final ConquestStage activeStage;
  final int? revealingChapterId;
  final double revealProgress;
  final ValueChanged<ConquestStage> onTapStage;
  final ValueChanged<ConquestStage> onTapChest;

  const ConquestChapterCanvas({
    super.key,
    required this.chapter,
    required this.chapterHeight,
    required this.nightFactor,
    required this.reduceMotion,
    required this.tiltListenable,
    required this.ambientAnimation,
    required this.shaderController,
    required this.activeStage,
    required this.revealingChapterId,
    required this.revealProgress,
    required this.onTapStage,
    required this.onTapChest,
  });

  double _currentPulseValue() {
    final v = ambientAnimation.value;
    return v < 0.5 ? v * 2.0 : (1.0 - v) * 2.0;
  }

  Widget _wrapTiltParallax({
    required double factorX,
    required double factorY,
    required Widget child,
  }) {
    if (reduceMotion) return child;
    return ValueListenableBuilder<Offset>(
      valueListenable: tiltListenable,
      child: child,
      builder: (_, tilt, cachedChild) => Transform.translate(
        offset: Offset(tilt.dx * factorX, tilt.dy * factorY),
        child: cachedChild,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ConquestCampaignService.instance;
    final progress = service.progress;
    final availability = service.getChapterAvailability(chapter.id);
    final isComingSoon = availability == CategoryAvailabilityStatus.comingSoon;
    final isUnlocked = !isComingSoon && service.isChapterUnlocked(chapter.id);
    final earnedStars = progress.starsInChapter(chapter.id);
    final starsRemaining = service.starsRemainingToUnlockChapter(chapter.id);

    final isRevealing = revealingChapterId == chapter.id;
    final fogReveal = isComingSoon
        ? 0.0
        : isRevealing
            ? revealProgress
            : (isUnlocked ? 1.0 : 0.0);

    final visibleStages = chapter.stages
        .where((s) => !service.isStageHidden(chapter.id, s.stageNumber))
        .toList();

    final starsByStage = <int, int>{
      for (final s in visibleStages)
        s.stageNumber: progress.starsForStage(chapter.id, s.stageNumber),
    };

    final lanternPos = activeStage.chapterId == chapter.id
        ? Offset(activeStage.x, activeStage.y)
        : const Offset(0.5, 0.5);
    final fogStatusLabel = isComingSoon
        ? service.getChapterComingSoonMessage(chapter.id)
        : (starsRemaining > 0
            ? 'يُفتح هذا الفصل بعد إكمال المعركة 10 وجمع $starsRemaining نجمة إضافية'
            : 'أكمل المعركة الفاصلة (10) في الفصل السابق لفتح هذا الإقليم');

    return SizedBox(
      key: ValueKey('conquest_chapter_${chapter.id}'),
      height: chapterHeight,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          return Stack(
            fit: StackFit.expand,
            children: [
              // LAYER 0: Static Biome Map Art (`cacheWidth: 720`, zero per-frame rebuilds)
              _wrapTiltParallax(
                factorX: -56.0,
                factorY: -36.0,
                child: RepaintBoundary(child: _buildBiomeBackground()),
              ),

              // LAYER 1: Atmosphere (isolated AnimatedBuilder ONLY when motion enabled)
              if (reduceMotion)
                ConquestAtmosphereOverlay(
                  shaderController: shaderController,
                  timeSeconds: 0.0,
                  nightFactor: nightFactor,
                  lanternNormalized: lanternPos,
                )
              else
                AnimatedBuilder(
                  animation: ambientAnimation,
                  builder: (_, __) => ConquestAtmosphereOverlay(
                    shaderController: shaderController,
                    timeSeconds: ambientAnimation.value * 6.0,
                    nightFactor: nightFactor,
                    lanternNormalized: lanternPos,
                  ),
                ),

              // LAYER 2: Static S-Curve Caravan Route (zero per-frame rebuilds)
              _wrapTiltParallax(
                factorX: 35.0,
                factorY: 22.5,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: ConquestPathPainter(
                      stages: visibleStages,
                      starsByStage: starsByStage,
                      activeStageNumber: activeStage.chapterId == chapter.id
                          ? activeStage.stageNumber
                          : -1,
                      isChapterUnlocked: isUnlocked,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),

              // LAYER 3: Elevated 2.5D Stage Nodes (AnimatedBuilder isolated ONLY to pulsing nodes)
              _wrapTiltParallax(
                factorX: 84.0,
                factorY: 54.0,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: visibleStages.map((stage) {
                    final nodeX = stage.x * width;
                    final nodeY = stage.y * height;
                    final stageStars = starsByStage[stage.stageNumber] ?? 0;
                    final stageComingSoon =
                        service.isStageComingSoon(chapter.id, stage.stageNumber);
                    final stageUnlocked =
                        service.isStageUnlocked(chapter.id, stage.stageNumber);
                    final isActive = activeStage.chapterId == chapter.id &&
                        activeStage.stageNumber == stage.stageNumber;
                    final isClaimed =
                        progress.isChestClaimed(chapter.id, stage.stageNumber);
                    final needsPulse = !reduceMotion &&
                        ((isActive && stageUnlocked && !stageComingSoon) ||
                            (stage.hasChest && stageStars >= 1 && !isClaimed));

                    Widget buildNode(double pulseVal) => ConquestStageNode(
                          stage: stage,
                          stars: stageStars,
                          isUnlocked: stageUnlocked,
                          isActiveFrontier: isActive,
                          isComingSoon: stageComingSoon,
                          isChestClaimed: isClaimed,
                          pulseValue: pulseVal,
                          onTapStage: () => onTapStage(stage),
                          onTapChest: stage.hasChest
                              ? () => onTapChest(stage)
                              : null,
                        );

                    return Positioned(
                      left: (nodeX - 69).clamp(4.0, (width - 142).clamp(4.0, width)),
                      top: (nodeY - (stage.isBoss ? 59 : 51))
                          .clamp(108.0, (height - 108).clamp(108.0, height)),
                      child: needsPulse
                          ? AnimatedBuilder(
                              animation: ambientAnimation,
                              builder: (_, __) => buildNode(_currentPulseValue()),
                            )
                          : buildNode(0.0),
                    );
                  }).toList(),
                ),
              ),

              // LAYER 4: Fog of War Veil (animated ONLY on locked/revealing chapters)
              if (fogReveal < 0.99)
                reduceMotion
                    ? ConquestChapterFog(
                        shaderController: shaderController,
                        timeSeconds: 0.0,
                        revealProgress: fogReveal,
                        isComingSoon: isComingSoon,
                        statusLabel: fogStatusLabel,
                      )
                    : AnimatedBuilder(
                        animation: ambientAnimation,
                        builder: (_, __) => ConquestChapterFog(
                          shaderController: shaderController,
                          timeSeconds: ambientAnimation.value * 6.0,
                          revealProgress: fogReveal,
                          isComingSoon: isComingSoon,
                          statusLabel: fogStatusLabel,
                        ),
                      ),

              // Static Chapter Andalusian Header Banner (zero per-frame rebuilds)
              Positioned(
                top: 6,
                left: 0,
                right: 0,
                child: ConquestChapterBanner(
                  chapter: chapter,
                  earnedStars: earnedStars,
                  isUnlocked: isUnlocked,
                  isComingSoon: isComingSoon,
                  starsRemaining: starsRemaining,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBiomeBackground() {
    final image = Image.asset(
      chapter.biomeAssetPath,
      fit: BoxFit.cover,
      cacheWidth: 720,
      errorBuilder: (_, __, ___) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFC29B61), Color(0xFF9C7644)],
          ),
        ),
      ),
    );

    if (chapter.biomeTintColor == null) return image;

    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        chapter.biomeTintColor!,
        chapter.biomeTintBlendMode,
      ),
      child: image,
    );
  }
}
