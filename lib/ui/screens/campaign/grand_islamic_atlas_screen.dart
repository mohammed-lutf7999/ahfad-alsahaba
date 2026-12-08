import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/cms_models.dart';
import '../../../data/models/conquest/conquest_chapters_catalog.dart';
import '../../../data/models/conquest/conquest_models.dart';
import '../../../data/services/conquest/conquest_campaign_service.dart';
import 'conquest_map_screen.dart';
import 'widgets/atlas_overlay_panels.dart';
import 'widgets/atlas_region_pin.dart';
import 'widgets/atlas_world_map_painter.dart';

/// Panoramic 2.5D Grand Islamic World Atlas («أطلس الفتوحات والتاريخ الإسلامي الكبير»)
/// displaying all 10 regions from Al-Andalus to Samarkand, Sindh & Constantinople
/// with pan/zoom `InteractiveViewer`, quick-jump ribbon, and 1-tap chapter jump.
class GrandIslamicAtlasScreen extends StatefulWidget {
  final bool returnChapterIdOnSelect;

  const GrandIslamicAtlasScreen({
    super.key,
    this.returnChapterIdOnSelect = true,
  });

  @override
  State<GrandIslamicAtlasScreen> createState() =>
      _GrandIslamicAtlasScreenState();
}

class _GrandIslamicAtlasScreenState extends State<GrandIslamicAtlasScreen>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _pulseController;
  late int _selectedChapterId;

  static const double _atlasWidth = 920.0;
  static const double _atlasHeight = 560.0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _selectedChapterId =
        ConquestCampaignService.instance.resolveActiveStage().chapterId;
    ConquestCampaignService.instance.addListener(_onServiceChanged);
    unawaited(ConquestCampaignService.instance.init());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pulseController.stop();
      _pulseController.value = 0.0;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _centerOnChapter(_selectedChapterId);
    });
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ConquestCampaignService.instance.removeListener(_onServiceChanged);
    _pulseController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  void _centerOnChapter(int chapterId) {
    if (!mounted) return;
    final chapter = ConquestChaptersCatalog.chapterById(chapterId);
    final viewport = MediaQuery.sizeOf(context);
    const scale = 1.05;
    final px = chapter.atlasPosition.dx * _atlasWidth * scale;
    final py = chapter.atlasPosition.dy * _atlasHeight * scale;
    final tx = (viewport.width * 0.5 - px)
        .clamp(viewport.width - _atlasWidth * scale, 0.0);
    final ty = (viewport.height * 0.36 - py)
        .clamp(viewport.height * 0.62 - _atlasHeight * scale, 0.0);
    _transformController.value = Matrix4.diagonal3Values(scale, scale, 1.0)
      ..setTranslationRaw(tx, ty, 0.0);
  }

  void _selectChapter(int chapterId) {
    unawaited(SoundService().playTap());
    unawaited(HapticService.instance.tap());
    setState(() => _selectedChapterId = chapterId);
    _centerOnChapter(chapterId);
  }

  void _enterSelectedChapter(ConquestChapter chapter) {
    unawaited(SoundService().playClick());
    unawaited(HapticService.instance.tap());
    if (widget.returnChapterIdOnSelect && Navigator.canPop(context)) {
      Navigator.pop<int>(context, chapter.id);
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ConquestMapScreen(initialChapterId: chapter.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final service = ConquestCampaignService.instance;
    final activeStage = service.resolveActiveStage();

    final visibleChapters = ConquestChaptersCatalog.chapters
        .where(
          (c) =>
              service.getChapterAvailability(c.id) !=
              CategoryAvailabilityStatus.hidden,
        )
        .toList();

    final selectedChapter = visibleChapters.firstWhere(
      (c) => c.id == _selectedChapterId,
      orElse: () => visibleChapters.first,
    );

    final unlockedIds = <int>{
      for (final ch in visibleChapters)
        if (service.getChapterAvailability(ch.id) ==
                CategoryAvailabilityStatus.open &&
            service.isChapterUnlocked(ch.id))
          ch.id,
    };

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: customTheme.deepBackground,
        body: SafeArea(
          child: Column(
            children: [
              AtlasTopHeaderBar(
                totalStars: service.progress.totalStars,
                maxStars: visibleChapters.length * 30,
                unlockedCount: unlockedIds.length,
                totalChapters: visibleChapters.length,
                onBack: () {
                  unawaited(SoundService().playBack());
                  Navigator.pop(context);
                },
              ),
              AtlasRegionRibbon(
                chapters: visibleChapters,
                unlockedIds: unlockedIds,
                selectedChapterId: selectedChapter.id,
                onSelectChapter: _selectChapter,
              ),
              Expanded(
                child: ClipRect(
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    constrained: false,
                    boundaryMargin: const EdgeInsets.all(64),
                    minScale: 0.72,
                    maxScale: 2.2,
                    child: SizedBox(
                      width: _atlasWidth,
                      height: _atlasHeight,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedBuilder(
                            animation: _pulseController,
                            builder: (_, __) => CustomPaint(
                              size: const Size(_atlasWidth, _atlasHeight),
                              painter: AtlasWorldMapPainter(
                                customTheme: customTheme,
                                chapters: visibleChapters,
                                unlockedChapterIds: unlockedIds,
                                pulsePhase: _pulseController.value,
                              ),
                            ),
                          ),
                          for (final ch in visibleChapters)
                            Positioned(
                              left: (ch.atlasPosition.dx * _atlasWidth) - 46,
                              top: (ch.atlasPosition.dy * _atlasHeight) - 24,
                              width: 92,
                              child: AtlasRegionPin(
                                chapter: ch,
                                earnedStars:
                                    service.progress.starsInChapter(ch.id),
                                isUnlocked: unlockedIds.contains(ch.id),
                                isComingSoon:
                                    service.getChapterAvailability(ch.id) ==
                                        CategoryAvailabilityStatus.comingSoon,
                                isSelected: ch.id == selectedChapter.id,
                                isFrontier: ch.id == activeStage.chapterId,
                                onTap: () => _selectChapter(ch.id),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              AtlasSelectedChapterCard(
                chapter: selectedChapter,
                isUnlocked: unlockedIds.contains(selectedChapter.id),
                onEnterChapter: () => _enterSelectedChapter(selectedChapter),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
