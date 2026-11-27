import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../../data/models/cms_models.dart';
import '../../../../data/models/conquest/conquest_chapters_catalog.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../../data/services/conquest/conquest_campaign_service.dart';
import '../conquest_shader_controller.dart';
import 'conquest_chapter_fog.dart';
import 'conquest_path_painter.dart';
import 'conquest_stage_node.dart';

/// 2.5D Commander's Tabletop Portrait Viewport (`Matrix4` perspective + 4-layer
/// Parallax + `sensors_plus` Low-Pass Gyroscope with touch-drag tilt fallback).
class ConquestMapViewport extends StatefulWidget {
  final ScrollController scrollController;
  final ConquestShaderController shaderController;
  final ConquestStage activeStage;
  final int? revealingChapterId;
  final double revealProgress;
  final ValueChanged<ConquestStage> onTapStage;
  final ValueChanged<ConquestStage> onTapChest;

  /// Fixed chapter canvas height used for deterministic scroll calculations.
  static const double chapterHeight = 760.0;

  const ConquestMapViewport({
    super.key,
    required this.scrollController,
    required this.shaderController,
    required this.activeStage,
    required this.revealingChapterId,
    required this.revealProgress,
    required this.onTapStage,
    required this.onTapChest,
  });

  @override
  State<ConquestMapViewport> createState() => _ConquestMapViewportState();
}

class _ConquestMapViewportState extends State<ConquestMapViewport>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambientController;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  double _tiltX = 0.0;
  double _tiltY = 0.0;
  bool _gyroActive = false;

  static const double _maxTiltRad = 0.048;
  static const double _lowPassAlpha = 0.14;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _initGyroscope();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      if (_ambientController.isAnimating) {
        _ambientController.stop();
        _ambientController.value = 0.0;
      }
    } else if (!_ambientController.isAnimating) {
      _ambientController.repeat();
    }
  }

  void _initGyroscope() {
    try {
      _gyroSub = gyroscopeEventStream().listen(
        (event) {
          if (!mounted) return;
          _gyroActive = true;
          final targetX = (event.y * 0.035).clamp(-_maxTiltRad, _maxTiltRad);
          final targetY = (event.x * 0.035).clamp(-_maxTiltRad, _maxTiltRad);
          setState(() {
            _tiltX = _tiltX + (targetX - _tiltX) * _lowPassAlpha;
            _tiltY = _tiltY + (targetY - _tiltY) * _lowPassAlpha;
          });
        },
        onError: (Object err) {
          _gyroActive = false;
          debugPrint('ConquestMapViewport gyroscope fallback to touch: $err');
        },
        cancelOnError: true,
      );
    } catch (e) {
      _gyroActive = false;
      debugPrint('ConquestMapViewport gyroscope unavailable (touch fallback): $e');
    }
  }

  void _handlePointerMove(PointerMoveEvent event, bool reduceMotion) {
    if (_gyroActive || reduceMotion) return;
    final nextX = (_tiltX + event.delta.dx * 0.0007).clamp(-_maxTiltRad, _maxTiltRad);
    final nextY = (_tiltY - event.delta.dy * 0.0005).clamp(-_maxTiltRad, _maxTiltRad);
    if ((nextX - _tiltX).abs() > 0.001 || (nextY - _tiltY).abs() > 0.001) {
      setState(() {
        _tiltX = nextX;
        _tiltY = nextY;
      });
    }
  }

  void _handlePointerUp() {
    if (_gyroActive) return;
    if (_tiltX.abs() > 0.002 || _tiltY.abs() > 0.002) {
      setState(() {
        _tiltX *= 0.4;
        _tiltY *= 0.4;
      });
    }
  }

  @override
  void dispose() {
    _gyroSub?.cancel();
    _gyroSub = null;
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final service = ConquestCampaignService.instance;
    final nightFactor =
        ConquestShaderController.computeNightFactor(DateTime.now());

    // Render chapters top-to-bottom as 4 -> 3 -> 2 -> 1 so marching upward
    // naturally advances from Stage 1 (bottom) to Stage 10 (top) across chapters!
    final visibleChapters = ConquestChaptersCatalog.chapters
        .where((c) =>
            service.getChapterAvailability(c.id) !=
            CategoryAvailabilityStatus.hidden)
        .toList()
        .reversed
        .toList();

    final perspectiveMatrix = Matrix4.identity();
    if (!reduceMotion) {
      perspectiveMatrix
        ..setEntry(3, 2, 0.0010)
        ..rotateX(_tiltY)
        ..rotateY(_tiltX);
    }

    return Listener(
      onPointerMove: (ev) => _handlePointerMove(ev, reduceMotion),
      onPointerUp: (_) => _handlePointerUp(),
      child: Transform(
        alignment: Alignment.center,
        transform: perspectiveMatrix,
        child: SingleChildScrollView(
          controller: widget.scrollController,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(top: 96, bottom: 132),
          child: Column(
            children: visibleChapters.map((chapter) {
              return _buildChapterSection(
                context: context,
                chapter: chapter,
                nightFactor: nightFactor,
                reduceMotion: reduceMotion,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildChapterSection({
    required BuildContext context,
    required ConquestChapter chapter,
    required double nightFactor,
    required bool reduceMotion,
  }) {
    final service = ConquestCampaignService.instance;
    final progress = service.progress;
    final availability = service.getChapterAvailability(chapter.id);
    final isComingSoon = availability == CategoryAvailabilityStatus.comingSoon;
    final isUnlocked = !isComingSoon && service.isChapterUnlocked(chapter.id);
    final earnedStars = progress.starsInChapter(chapter.id);
    final starsRemaining = service.starsRemainingToUnlockChapter(chapter.id);

    final isRevealing = widget.revealingChapterId == chapter.id;
    final fogReveal = isComingSoon
        ? 0.0
        : isRevealing
            ? widget.revealProgress
            : (isUnlocked ? 1.0 : 0.0);

    final visibleStages = chapter.stages
        .where((s) => !service.isStageHidden(chapter.id, s.stageNumber))
        .toList();

    final starsByStage = <int, int>{
      for (final s in visibleStages)
        s.stageNumber: progress.starsForStage(chapter.id, s.stageNumber),
    };

    final parallaxOffsetX = reduceMotion ? 0.0 : _tiltX * 140.0;
    final parallaxOffsetY = reduceMotion ? 0.0 : _tiltY * 90.0;

    return SizedBox(
      key: ValueKey('conquest_chapter_${chapter.id}'),
      height: ConquestMapViewport.chapterHeight,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          return AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) {
              final animVal = reduceMotion ? 0.0 : _ambientController.value;
              final timeSeconds = animVal * 6.0;
              final pulseVal = reduceMotion
                  ? 0.0
                  : (animVal < 0.5 ? animVal * 2.0 : (1.0 - animVal) * 2.0);

              final lanternPos = widget.activeStage.chapterId == chapter.id
                  ? Offset(widget.activeStage.x, widget.activeStage.y)
                  : const Offset(0.5, 0.5);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // LAYER 0: Biome Map Art (`cacheWidth: 720`, subtle tint for Ch2-4)
                  RepaintBoundary(
                    child: Transform.translate(
                      offset: Offset(-parallaxOffsetX * 0.4, -parallaxOffsetY * 0.4),
                      child: _buildBiomeBackground(chapter),
                    ),
                  ),

                  // LAYER 1: Atmosphere (Water Shimmer + Day/Night Lighting)
                  ConquestAtmosphereOverlay(
                    shaderController: widget.shaderController,
                    timeSeconds: timeSeconds,
                    nightFactor: nightFactor,
                    lanternNormalized: lanternPos,
                  ),

                  // LAYER 2: S-Curve Conquest Caravan Route & Directional Arrow
                  RepaintBoundary(
                    child: Transform.translate(
                      offset: Offset(parallaxOffsetX * 0.25, parallaxOffsetY * 0.25),
                      child: CustomPaint(
                        painter: ConquestPathPainter(
                          stages: visibleStages,
                          starsByStage: starsByStage,
                          activeStageNumber:
                              widget.activeStage.chapterId == chapter.id
                                  ? widget.activeStage.stageNumber
                                  : -1,
                          isChapterUnlocked: isUnlocked,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),

                  // LAYER 3: Elevated 2.5D Stage Nodes, Boss Shields & Chests
                  ...visibleStages.map((stage) {
                    final nodeX = stage.x * width + parallaxOffsetX * 0.6;
                    final nodeY = stage.y * height + parallaxOffsetY * 0.6;
                    final stageComingSoon =
                        service.isStageComingSoon(chapter.id, stage.stageNumber);
                    final stageUnlocked =
                        service.isStageUnlocked(chapter.id, stage.stageNumber);
                    final isActive =
                        widget.activeStage.chapterId == chapter.id &&
                        widget.activeStage.stageNumber == stage.stageNumber;

                    return Positioned(
                      left: (nodeX - 69).clamp(4.0, (width - 142).clamp(4.0, width)),
                      top: (nodeY - (stage.isBoss ? 64 : 57))
                          .clamp(78.0, (height - 122).clamp(78.0, height)),
                      child: ConquestStageNode(
                        stage: stage,
                        stars: starsByStage[stage.stageNumber] ?? 0,
                        isUnlocked: stageUnlocked,
                        isActiveFrontier: isActive,
                        isComingSoon: stageComingSoon,
                        isChestClaimed: progress.isChestClaimed(
                          chapter.id,
                          stage.stageNumber,
                        ),
                        pulseValue: pulseVal,
                        onTapStage: () => widget.onTapStage(stage),
                        onTapChest: stage.hasChest
                            ? () => widget.onTapChest(stage)
                            : null,
                      ),
                    );
                  }),

                  // LAYER 4: Fog of War Veil over Locked / Coming-Soon Chapters
                  ConquestChapterFog(
                    shaderController: widget.shaderController,
                    timeSeconds: timeSeconds,
                    revealProgress: fogReveal,
                    isComingSoon: isComingSoon,
                    statusLabel: isComingSoon
                        ? service.getChapterComingSoonMessage(chapter.id)
                        : (starsRemaining > 0
                            ? 'يُفتح هذا الفصل بعد إكمال المعركة 10 وجمع $starsRemaining نجمة إضافية'
                            : 'أكمل المعركة الفاصلة (10) في الفصل السابق لفتح هذا الإقليم'),
                  ),

                  // Chapter Andalusian Header Banner at top of each chapter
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
          );
        },
      ),
    );
  }

  Widget _buildBiomeBackground(ConquestChapter chapter) {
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
