import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../../data/models/cms_models.dart';
import '../../../../data/models/conquest/conquest_chapters_catalog.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../../data/services/conquest/conquest_campaign_service.dart';
import '../conquest_shader_controller.dart';
import 'conquest_chapter_canvas.dart';

/// 2.5D Commander's Tabletop Portrait Viewport (`Matrix4` perspective + 4-layer
/// Parallax + `sensors_plus` `SensorInterval.uiInterval` Low-Pass Gyroscope
/// driven via `ValueNotifier<Offset>` for zero-`setState` 60–120 FPS rendering).
class ConquestMapViewport extends StatefulWidget {
  final ScrollController scrollController;
  final ConquestShaderController shaderController;
  final ConquestStage activeStage;
  final int? revealingChapterId;
  final double revealProgress;
  final ValueChanged<ConquestStage> onTapStage;
  final ValueChanged<ConquestStage> onTapChest;

  /// Balanced chapter canvas height (`860dp`) preserving the `9:16` biome road
  /// alignment while guaranteeing clean top clearance below locked/unlocked
  /// chapter banners (`>= 108dp`) and zero overlap between Stages 9 & 10 or
  /// floating treasure chests (`+350` / `+500`).
  static const double chapterHeight = 860.0;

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
  final ValueNotifier<Offset> _tiltNotifier = ValueNotifier<Offset>(Offset.zero);
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  bool _gyroActive = false;

  static const double _maxTiltRad = 0.048;
  static const double _lowPassAlpha = 0.14;
  static const double _tiltDeadbandRad = 0.002;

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
      _gyroSub = gyroscopeEventStream(
        samplingPeriod: SensorInterval.uiInterval,
      ).listen(
        (event) {
          if (!mounted) return;
          _gyroActive = true;
          final targetX = (event.y * 0.035).clamp(-_maxTiltRad, _maxTiltRad);
          final targetY = (event.x * 0.035).clamp(-_maxTiltRad, _maxTiltRad);
          final cur = _tiltNotifier.value;
          final nextX = cur.dx + (targetX - cur.dx) * _lowPassAlpha;
          final nextY = cur.dy + (targetY - cur.dy) * _lowPassAlpha;
          if ((nextX - cur.dx).abs() >= _tiltDeadbandRad ||
              (nextY - cur.dy).abs() >= _tiltDeadbandRad) {
            _tiltNotifier.value = Offset(nextX, nextY);
          }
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
    final cur = _tiltNotifier.value;
    final nextX = (cur.dx + event.delta.dx * 0.0007).clamp(-_maxTiltRad, _maxTiltRad);
    final nextY = (cur.dy - event.delta.dy * 0.0005).clamp(-_maxTiltRad, _maxTiltRad);
    if ((nextX - cur.dx).abs() >= _tiltDeadbandRad ||
        (nextY - cur.dy).abs() >= _tiltDeadbandRad) {
      _tiltNotifier.value = Offset(nextX, nextY);
    }
  }

  void _handlePointerUp() {
    if (_gyroActive) return;
    final cur = _tiltNotifier.value;
    if (cur.dx.abs() > _tiltDeadbandRad || cur.dy.abs() > _tiltDeadbandRad) {
      _tiltNotifier.value = Offset(cur.dx * 0.4, cur.dy * 0.4);
    }
  }

  @override
  void dispose() {
    _gyroSub?.cancel();
    _gyroSub = null;
    _tiltNotifier.dispose();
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

    // Virtualized ListView with fixed `itemExtent` keeps GPU texture memory O(1)
    // across all 10 chapters (8,600dp vertical tabletop) while preserving exact
    // pixel-accurate `_scrollToStage` offsets.
    final mapScrollView = ListView.builder(
      controller: widget.scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(top: 96, bottom: 132),
      itemCount: visibleChapters.length,
      itemExtent: ConquestMapViewport.chapterHeight,
      cacheExtent: ConquestMapViewport.chapterHeight * 0.65,
      itemBuilder: (context, index) {
        final chapter = visibleChapters[index];
        return ConquestChapterCanvas(
          chapter: chapter,
          chapterHeight: ConquestMapViewport.chapterHeight,
          nightFactor: nightFactor,
          reduceMotion: reduceMotion,
          tiltListenable: _tiltNotifier,
          ambientAnimation: _ambientController,
          shaderController: widget.shaderController,
          activeStage: widget.activeStage,
          revealingChapterId: widget.revealingChapterId,
          revealProgress: widget.revealProgress,
          onTapStage: widget.onTapStage,
          onTapChest: widget.onTapChest,
        );
      },
    );

    return Listener(
      onPointerMove: (ev) => _handlePointerMove(ev, reduceMotion),
      onPointerUp: (_) => _handlePointerUp(),
      child: reduceMotion
          ? mapScrollView
          : ValueListenableBuilder<Offset>(
              valueListenable: _tiltNotifier,
              child: mapScrollView,
              builder: (_, tilt, cachedChild) {
                final matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0010)
                  ..rotateX(tilt.dy)
                  ..rotateY(tilt.dx);
                return Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: cachedChild,
                );
              },
            ),
    );
  }
}
