import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/app_routes.dart';
import '../../core/haptic_service.dart';
import '../../core/size_config.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/local/shared_prefs_service.dart';
import '../../data/services/achievement_service.dart';
import '../../data/services/app_control_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/floating_zikr_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/profile_service.dart';
import '../../data/services/progression_service.dart';
import '../../data/services/quote_service.dart';
import '../../data/services/royal_inbox_service.dart';
import '../../data/services/viral_growth_service.dart';
import '../dialogs/app_control_dialogs.dart';
import '../dialogs/app_dialogs.dart';
import '../widgets/coach_mark_overlay.dart';
import '../widgets/home_dynamic_event_banner.dart';
import '../widgets/in_app_zikr_capsule.dart';
import '../widgets/islamic_quote_card.dart';
import '../widgets/navigation/royal_bottom_nav_bar.dart';
import 'home/widgets/home_app_bar.dart';
import 'home/widgets/home_glory_panel.dart';
import 'home/widgets/home_logo_with_effects.dart';
import 'home/widgets/home_player_hub_sheet.dart';
import 'home/widgets/home_start_button.dart';
import 'home/widgets/home_tutorial_steps.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late final Listenable _controlListenable;
  final ValueNotifier<bool> _speedDialOpenNotifier = ValueNotifier<bool>(false);
  OverlayEntry? _tutorialOverlayEntry;
  Timer? _inAppZikrTimer;
  bool _quotesLoaded = false;
  bool _gateCheckScheduled = false;
  bool _isExitDialogOpen = false;
  final int _bottomNavIndex = 0;

  final GlobalKey _profileKey = GlobalKey();
  final GlobalKey _quoteKey = GlobalKey();
  final GlobalKey _startKey = GlobalKey();
  final GlobalKey _libraryKey = GlobalKey();
  final GlobalKey _challengeKey = GlobalKey();
  final GlobalKey _achievementsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();

    ProfileService.instance.addListener(_onProfileChanged);
    ProgressionService.instance.addListener(_onProfileChanged);
    AchievementService.instance.addListener(_onProfileChanged);
    AuthService().addListener(_onProfileChanged);

    final control = AppControlService.instance;
    _controlListenable = Listenable.merge([
      control.featureFlagsNotifier,
      control.activeEventNotifier,
      control.releaseConfigNotifier,
      control.pendingAnnouncementsNotifier,
      control.playerPermissionsNotifier,
    ]);
    _controlListenable.addListener(_onControlStateChanged);

    _loadQuotes();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(RoyalInboxService.instance.initFromCache());
      unawaited(AchievementService.instance.reconcileAchievements());
      AppControlCoordinator.instance.markAppReadyForGates();
      NotificationService.markNavigationReady();
      ViralGrowthService.instance.attachHomeDeepLinkHandler(context);
      AppControlService.instance.refreshTimedVisualState();
      unawaited(AppControlService.instance.syncPlayerDirectory());
      final showedGate = await AppControlCoordinator.instance.checkAndPresent(
        context,
      );
      if (!mounted) return;
      unawaited(NotificationService.ensurePermissionsAndSchedule());
      unawaited(
        NotificationService.notifyNewAnnouncementsIfNeeded(
          AppControlService.instance.pendingAnnouncementsNotifier.value,
        ),
      );
      if (showedGate) return;
      await _checkTutorial();
      _scheduleAutoInAppZikr();
    });
  }

  void _scheduleAutoInAppZikr() {
    _inAppZikrTimer?.cancel();
    _inAppZikrTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || _tutorialOverlayEntry != null) return;
      if (FloatingZikrService.instance.shouldAutoShowInAppCapsule()) {
        InAppZikrCapsule.show(context);
      }
    });
  }

  void _onControlStateChanged() {
    if (!mounted) return;
    setState(() {});
    final service = AppControlService.instance;
    unawaited(
      NotificationService.notifyNewAnnouncementsIfNeeded(
        service.pendingAnnouncementsNotifier.value,
      ),
    );
    final hasPendingGate =
        (service.releaseConfigNotifier.value.maintenanceMode &&
            !service.canBypassMaintenance) ||
        (!service.isAdminNotifier.value &&
            service.playerPermissionsNotifier.value.isEffectivelyBannedNow) ||
        service.releaseConfigNotifier.value.isForceUpdateRequired(
          service.effectiveBuildNumber,
        ) ||
        service.pendingAnnouncementsNotifier.value.isNotEmpty;
    if (!hasPendingGate || _gateCheckScheduled) return;
    _gateCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _gateCheckScheduled = false;
      if (!mounted) return;
      unawaited(AppControlCoordinator.instance.checkAndPresent(context));
    });
  }

  Future<void> _checkTutorial() async {
    final hasSeen = await SharedPrefsService.getHasSeenTutorial();
    if (!hasSeen && mounted) _showTutorial();
  }

  void _dismissTutorialOverlay({bool markSeen = false}) {
    final entry = _tutorialOverlayEntry;
    _tutorialOverlayEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
    if (markSeen) {
      unawaited(SharedPrefsService.setHasSeenTutorial(true));
    }
  }

  void _showTutorial() {
    if (_tutorialOverlayEntry != null) return;
    final overlayState = Overlay.of(context);
    final steps = buildHomeTutorialSteps(
      profileKey: _profileKey,
      startKey: _startKey,
      quoteKey: _quoteKey,
      challengeKey: _challengeKey,
      libraryKey: _libraryKey,
      achievementsKey: _achievementsKey,
    );

    final entry = OverlayEntry(
      builder: (_) => CoachMarkOverlay(
        steps: steps,
        onFinished: () => _dismissTutorialOverlay(markSeen: true),
        onSkipped: () => _dismissTutorialOverlay(markSeen: true),
      ),
    );
    _tutorialOverlayEntry = entry;
    overlayState.insert(entry);
  }

  Future<void> _handleHomeBackPress() async {
    if (!mounted) return;
    // 1. Close active CoachMark tutorial overlay before prompting app exit.
    if (_tutorialOverlayEntry != null) {
      unawaited(SoundService().playBack());
      unawaited(HapticService.instance.tap());
      _dismissTutorialOverlay(markSeen: true);
      return;
    }
    // 2. Close expanded HomeSpeedDial menu before prompting app exit.
    if (_speedDialOpenNotifier.value) {
      unawaited(SoundService().playBack());
      unawaited(HapticService.instance.tap());
      _speedDialOpenNotifier.value = false;
      return;
    }
    // 3. Prevent stacked exit confirmation dialogs on rapid double-back.
    if (_isExitDialogOpen) return;
    _isExitDialogOpen = true;
    unawaited(SoundService().playBack());
    unawaited(HapticService.instance.tap());
    try {
      final confirmed = await AppDialogs.showExitConfirmationDialog(
        context,
        title: 'هل تود مغادرة الميدان؟',
        message: 'تقدمك محفوظ بأمان. هل ترغب حقاً في إغلاق التطبيق؟',
        confirmLabel: 'إغلاق التطبيق',
        cancelLabel: 'البقاء في التطبيق',
        icon: Icons.exit_to_app_rounded,
      );
      if (confirmed == true && mounted) {
        await SystemNavigator.pop();
      }
    } finally {
      _isExitDialogOpen = false;
    }
  }

  Future<void> _loadQuotes() async {
    await QuoteService.instance.loadQuotes();
    if (mounted) setState(() => _quotesLoaded = true);
  }

  @override
  void dispose() {
    _inAppZikrTimer?.cancel();
    _inAppZikrTimer = null;
    _dismissTutorialOverlay();
    InAppZikrCapsule.dismissActive();
    ViralGrowthService.instance.detachHomeDeepLinkHandler();
    ProfileService.instance.removeListener(_onProfileChanged);
    ProgressionService.instance.removeListener(_onProfileChanged);
    AchievementService.instance.removeListener(_onProfileChanged);
    AuthService().removeListener(_onProfileChanged);
    _controlListenable.removeListener(_onControlStateChanged);
    _speedDialOpenNotifier.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) setState(() {});
  }

  void _refreshProfile() {
    if (!mounted) return;
    setState(() {});
    if (FloatingZikrService.instance.shouldAutoShowInAppCapsule()) {
      InAppZikrCapsule.show(context);
    }
  }

  Future<void> _handleBottomNavTap(int index) async {
    final navigated = await handleHomeBottomNavTap(context, index);
    if (navigated) _refreshProfile();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    final profile = ProfileService.instance.activeProfile;
    final newAchievements = AchievementService.instance.newAchievementsCount;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_handleHomeBackPress());
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        extendBody: true,
        appBar: HomeAppBar(
          profile: profile,
          newAchievements: newAchievements,
          profileKey: _profileKey,
          achievementsKey: _achievementsKey,
          challengeKey: _challengeKey,
          speedDialOpenNotifier: _speedDialOpenNotifier,
          onOpenPlayerHub: () {
            if (profile == null) return;
            showHomePlayerHubSheet(
              context,
              playerCode: profile.playerCode,
              onRefresh: _refreshProfile,
            );
          },
          onRefresh: _refreshProfile,
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: RoyalBottomNavBar(
            currentIndex: _bottomNavIndex,
            onTap: _handleBottomNavTap,
            libraryKey: _libraryKey,
          ),
        ),
        body: Container(
          decoration: BoxDecoration(
            gradient: AppCustomTheme.of(context).backgroundGradient,
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final control = AppControlService.instance;
                final activeEvent = control.activeEventNotifier.value;
                final hasActiveBanner =
                    control.featureFlagsNotifier.value.showEventBanner &&
                    activeEvent != null &&
                    activeEvent.isCurrentlyActiveAt(DateTime.now().toUtc());
                final isVerySmall =
                    constraints.maxHeight < (hasActiveBanner ? 640 : 590);
                final hPad = getProportionateScreenWidth(20);

                final content = Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (profile != null)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 2),
                        child: HomeGloryPanel(profile: profile, onRefresh: _refreshProfile),
                      ),
                    Flexible(
                      flex: 2,
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: Center(
                            child: HomeLogoWithEffects(
                              customSize: (constraints.maxHeight *
                                      (hasActiveBanner ? 0.14 : 0.175))
                                  .clamp(84.0, 126.0),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const HomeDynamicEventBanner(),
                    if (_quotesLoaded && QuoteService.instance.dailyQuotes.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 3),
                        child: Container(
                          key: _quoteKey,
                          child: IslamicQuoteCard(quotes: QuoteService.instance.dailyQuotes),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 4),
                      child: HomeStartButton(
                        key: _startKey,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.categories),
                        onConquestMapTap: () =>
                            Navigator.pushNamed(context, AppRoutes.conquestMap),
                      ),
                    ),
                    const SizedBox(height: 62),
                  ],
                );

                if (isVerySmall) {
                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(child: content),
                    ),
                  );
                }
                return content;
              },
            ),
          ),
        ),
      ),
    );
  }
}
