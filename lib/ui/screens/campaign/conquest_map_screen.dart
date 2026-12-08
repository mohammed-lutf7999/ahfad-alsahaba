import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/app_routes.dart';
import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/cms_models.dart';
import '../../../data/models/conquest/conquest_chapters_catalog.dart';
import '../../../data/models/conquest/conquest_models.dart';
import '../../../data/services/conquest/conquest_campaign_service.dart';
import '../../../data/services/profile_service.dart';
import 'conquest_battle_screen.dart';
import 'conquest_shader_controller.dart';
import 'grand_islamic_atlas_screen.dart';
import 'widgets/conquest_hud_overlay.dart';
import 'widgets/conquest_map_viewport.dart';
import 'widgets/conquest_micro_lore_sheet.dart';
import 'widgets/conquest_scrolls_sheet.dart';

/// Main Portrait-First 2.5D Interactive Conquest Map Screen («طاولة القائد 2.5D»).
class ConquestMapScreen extends StatefulWidget {
  final int? initialChapterId;

  const ConquestMapScreen({
    super.key,
    this.initialChapterId,
  });

  @override
  State<ConquestMapScreen> createState() => _ConquestMapScreenState();
}

class _ConquestMapScreenState extends State<ConquestMapScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final ConquestShaderController _shaderController;
  late final AnimationController _fogRevealController;

  int? _revealingChapterId;
  bool _hasAutoScrolled = false;

  @override
  void initState() {
    super.initState();
    _shaderController = ConquestShaderController();
    _fogRevealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _fogRevealController.addStatusListener(_onFogRevealStatus);

    ConquestCampaignService.instance.addListener(_onStateChanged);
    ProfileService.instance.addListener(_onStateChanged);
    _shaderController.addListener(_onStateChanged);

    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    await ConquestCampaignService.instance.init();
    unawaited(_shaderController.loadShaders());
    unawaited(
      ConquestCampaignService.instance
          .syncFromCloud()
          .then((_) => ConquestCampaignService.instance.flushPendingSync()),
    );
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_hasAutoScrolled) {
        _hasAutoScrolled = true;
        final initialCh = widget.initialChapterId;
        final targetStage = initialCh != null
            ? (ConquestChaptersCatalog.stageById(initialCh, 1) ??
                ConquestCampaignService.instance.resolveActiveStage())
            : ConquestCampaignService.instance.resolveActiveStage();
        _scrollToStage(targetStage, animate: false);
      }
    });
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _onFogRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _revealingChapterId = null);
    }
  }

  @override
  void dispose() {
    ConquestCampaignService.instance.removeListener(_onStateChanged);
    ProfileService.instance.removeListener(_onStateChanged);
    _shaderController.removeListener(_onStateChanged);
    _fogRevealController.removeStatusListener(_onFogRevealStatus);
    _fogRevealController.dispose();
    _shaderController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToStage(ConquestStage stage, {bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final service = ConquestCampaignService.instance;
    final visibleChapters = ConquestChaptersCatalog.chapters
        .where((c) =>
            service.getChapterAvailability(c.id) !=
            CategoryAvailabilityStatus.hidden)
        .toList()
        .reversed
        .toList();

    final idx = visibleChapters.indexWhere((c) => c.id == stage.chapterId);
    if (idx < 0) return;

    final viewportHeight = _scrollController.position.viewportDimension;
    final stageAbsoluteY = 96.0 +
        (idx * ConquestMapViewport.chapterHeight) +
        (stage.y * ConquestMapViewport.chapterHeight);
    final targetOffset = (stageAbsoluteY - viewportHeight * 0.55)
        .clamp(0.0, _scrollController.position.maxScrollExtent);

    if (animate) {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(targetOffset);
    }
  }

  void _handleTapStage(ConquestStage stage) {
    unawaited(SoundService().playTap());
    unawaited(HapticService.instance.tap());
    final service = ConquestCampaignService.instance;
    final stars = service.progress.starsForStage(
      stage.chapterId,
      stage.stageNumber,
    );
    final isComingSoon =
        service.isStageComingSoon(stage.chapterId, stage.stageNumber);
    final isUnlocked =
        service.isStageUnlocked(stage.chapterId, stage.stageNumber);
    final isChestClaimed = service.progress.isChestClaimed(
      stage.chapterId,
      stage.stageNumber,
    );

    String? lockReason;
    if (isComingSoon) {
      lockReason = service.getChapterComingSoonMessage(stage.chapterId);
    } else if (!service.isChapterUnlocked(stage.chapterId)) {
      final remaining = service.starsRemainingToUnlockChapter(stage.chapterId);
      lockReason = remaining > 0
          ? '🔒 افتح الفصل السابق (10) واجمع $remaining نجمة إضافية'
          : '🔒 أكمل المعركة الفاصلة (10) في الفصل السابق';
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.84),
      builder: (sheetCtx) {
        return ConquestMicroLoreSheet(
          stage: stage,
          earnedStars: stars,
          isUnlocked: isUnlocked,
          isComingSoon: isComingSoon,
          isChestClaimed: isChestClaimed,
          lockReason: lockReason,
          onStartBattle: () {
            Navigator.pop(sheetCtx);
            unawaited(_launchBattle(stage));
          },
        );
      },
    );
  }

  Future<void> _handleTapChest(ConquestStage stage) async {
    final result = await ConquestCampaignService.instance.claimChest(
      stage.chapterId,
      stage.stageNumber,
    );
    if (!mounted) return;
    if (result.success) {
      unawaited(SoundService().playChestOpen());
      unawaited(HapticService.instance.chestOpen());
    } else {
      unawaited(SoundService().playClick());
      unawaited(HapticService.instance.tap());
    }
    final customTheme = AppCustomTheme.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                result.success
                    ? Icons.card_giftcard_rounded
                    : Icons.lock_outline_rounded,
                color: customTheme.sovereignAccent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: result.success
              ? const Color(0xFF14532D)
              : customTheme.surfaceCard,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: customTheme.sovereignAccent.withValues(alpha: 0.78),
              width: 1.2,
            ),
          ),
        ),
      );
  }

  Future<void> _launchBattle(ConquestStage stage) async {
    final outcome = await Navigator.push<ConquestStageOutcome?>(
      context,
      MaterialPageRoute(
        builder: (_) => ConquestBattleScreen(stage: stage),
      ),
    );
    if (!mounted) return;

    if (outcome?.newlyUnlockedChapter != null) {
      final newCh = outcome!.newlyUnlockedChapter!;
      setState(() => _revealingChapterId = newCh);
      final target = ConquestChaptersCatalog.stageById(newCh, 1);
      if (target != null) {
        _scrollToStage(target, animate: true);
      }
      unawaited(SoundService().playChapterUnlock());
      unawaited(HapticService.instance.victoryPulse());
      _fogRevealController.forward(from: 0.0);
    }
  }

  Future<void> _openGrandAtlas() async {
    unawaited(SoundService().playPapyrusFlip());
    unawaited(HapticService.instance.tap());
    final selectedChapterId = await Navigator.push<int?>(
      context,
      MaterialPageRoute(
        builder: (_) => const GrandIslamicAtlasScreen(),
      ),
    );
    if (!mounted || selectedChapterId == null) return;
    final target = ConquestChaptersCatalog.stageById(selectedChapterId, 5) ??
        ConquestChaptersCatalog.stageById(selectedChapterId, 1);
    if (target != null) {
      _scrollToStage(target, animate: true);
    }
  }

  void _openScrollsSheet() {
    unawaited(SoundService().playPapyrusFlip());
    unawaited(HapticService.instance.tap());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.84),
      builder: (_) => ConquestScrollsSheet(
        unlockedScrollIds: ConquestCampaignService.instance.progress.unlockedScrolls,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final service = ConquestCampaignService.instance;
    final profile = ProfileService.instance.activeProfile;
    final activeStage = service.resolveActiveStage();

    final visibleChapterCount = ConquestChaptersCatalog.chapters
        .where(
          (c) =>
              service.getChapterAvailability(c.id) !=
              CategoryAvailabilityStatus.hidden,
        )
        .length;
    final maxStars = (visibleChapterCount > 0 ? visibleChapterCount : 10) * 30;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: customTheme.deepBackground,
        body: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _fogRevealController,
              builder: (context, _) {
                return ConquestMapViewport(
                  scrollController: _scrollController,
                  shaderController: _shaderController,
                  activeStage: activeStage,
                  revealingChapterId: _revealingChapterId,
                  revealProgress: _fogRevealController.value,
                  onTapStage: _handleTapStage,
                  onTapChest: _handleTapChest,
                );
              },
            ),
            ConquestHudOverlay(
              coins: profile?.coins ?? 0,
              totalStars: service.progress.totalStars,
              maxStars: maxStars,
              unlockedScrollsCount: service.progress.unlockedScrolls.length,
              totalScrollsCount: ConquestChaptersCatalog.totalScrollsCount,
              activeStage: activeStage,
              onBack: () {
                unawaited(SoundService().playBack());
                unawaited(HapticService.instance.tap());
                Navigator.pop(context);
              },
              onTapAtlas: () => unawaited(_openGrandAtlas()),
              onTapScrolls: _openScrollsSheet,
              onTapPrimaryBattle: () => _handleTapStage(activeStage),
              onTapMissions: () =>
                  Navigator.pushNamed(context, AppRoutes.achievements),
              onTapStore: () =>
                  Navigator.pushNamed(context, AppRoutes.knightsStore),
            ),
          ],
        ),
      ),
    );
  }
}
