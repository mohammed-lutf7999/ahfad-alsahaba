import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/haptic_service.dart';
import '../../../../core/size_config.dart';
import '../../../../core/sound_service.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/app_control_models.dart';
import '../../../../data/services/app_control_service.dart';
import '../../../../data/services/auth_service.dart';
import '../../../widgets/top_notification.dart';
import '../../multiplayer/lobby_screen.dart';

/// تخطيط الهرم (`1 + 2`) للشاشة الرئيسية:
/// - الصف العلوي (Full Width `52dp`): زر «ابدأ التحدي» اللامع بلون الثيم المفعّل
/// - الصف السفلي (`50% / 50%` بارتفاع `46dp`): «خريطة الفتوحات» يميناً + «تحدي أونلاين» يساراً
class HomeStartButton extends StatefulWidget {
  final VoidCallback onTap;
  final VoidCallback? onConquestMapTap;
  final VoidCallback? onOnlineBattleTap;

  const HomeStartButton({
    super.key,
    required this.onTap,
    this.onConquestMapTap,
    this.onOnlineBattleTap,
  });

  @override
  State<HomeStartButton> createState() => _HomeStartButtonState();
}

class _HomeStartButtonState extends State<HomeStartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_shimmerController.isAnimating) {
        _shimmerController.stop();
        _shimmerController.value = 0.0;
      }
    } else if (!_shimmerController.isAnimating) {
      _shimmerController.repeat(reverse: false);
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final primaryBtn = SizedBox(
      width: double.infinity,
      height: 52,
      child: _buildPrimaryChallengeButton(customTheme),
    );

    if (widget.onConquestMapTap == null) {
      return primaryBtn;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        primaryBtn,
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Expanded(child: _buildConquestMapButton(customTheme)),
              const SizedBox(width: 10),
              Expanded(child: _buildOnlineChallengeButton(customTheme)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConquestMapButton(AppCustomTheme customTheme) {
    return ListenableBuilder(
      listenable: AppControlService.instance,
      builder: (context, _) {
        final allowed =
            AppControlService.instance.isFeatureEnabled('conquest_map');
        return _buildSecondaryModeButton(
          key: const ValueKey('home_conquest_map_btn'),
          label: 'خريطة الفتوحات',
          icon: allowed ? Icons.map_rounded : Icons.lock_clock_rounded,
          colors: allowed
              ? const [Color(0xFF14533C), Color(0xFF0A2E22)]
              : const [Color(0xFF334155), Color(0xFF1E293B)],
          accent: customTheme.sovereignAccent,
          enabled: allowed,
          onTap: () {
            if (!allowed) {
              TopNotification.showError(
                context,
                'خريطة الفتوحات متوقفة مؤقتاً من الإدارة 🔒',
              );
              return;
            }
            widget.onConquestMapTap!();
          },
        );
      },
    );
  }

  Widget _buildOnlineChallengeButton(AppCustomTheme customTheme) {
    return ValueListenableBuilder<AppFeatureFlags>(
      valueListenable: AppControlService.instance.featureFlagsNotifier,
      builder: (context, flags, _) => ValueListenableBuilder<PlayerPermissions>(
        valueListenable: AppControlService.instance.playerPermissionsNotifier,
        builder: (context, perms, _) {
          final isAdmin = AppControlService.instance.isAdminNotifier.value;
          final isLoggedIn = AuthService().isLoggedIn;
          final banned = !isAdmin && isLoggedIn && perms.isEffectivelyBannedNow;
          final onlineAllowed = !isLoggedIn
              ? (isAdmin || flags.onlineMultiplayer)
              : (!banned &&
                  AppControlService.instance
                      .isFeatureEnabled('online_multiplayer'));

          return _buildSecondaryModeButton(
            key: const ValueKey('home_online_battle_btn'),
            label: 'تحدي أونلاين',
            icon: onlineAllowed
                ? Icons.language_rounded
                : Icons.lock_clock_rounded,
            colors: onlineAllowed
                ? const [Color(0xFF172D5C), Color(0xFF0A1633)]
                : const [Color(0xFF334155), Color(0xFF1E293B)],
            accent: customTheme.sovereignAccent,
            enabled: onlineAllowed,
            showLiveDot: onlineAllowed,
            onTap: () {
              if (!onlineAllowed) {
                TopNotification.showError(
                  context,
                  !flags.onlineMultiplayer
                      ? 'المباريات الأونلاين متوقفة مؤقتاً للصيانة ⚙️'
                      : 'تم تقييد اللعب الأونلاين على هذا الحساب من الإدارة 🔒',
                );
                return;
              }
              if (widget.onOnlineBattleTap != null) {
                widget.onOnlineBattleTap!();
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LobbyScreen()),
                );
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildSecondaryModeButton({
    required Key key,
    required String label,
    required IconData icon,
    required List<Color> colors,
    required Color accent,
    required bool enabled,
    bool showLiveDot = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: () {
        unawaited(SoundService().playClick());
        unawaited(HapticService.instance.tap());
        onTap();
      },
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: enabled
                ? accent.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.25),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.34),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            if (enabled)
              BoxShadow(color: accent.withValues(alpha: 0.14), blurRadius: 8),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.rtl,
              children: [
                if (showLiveDot) ...[
                  Container(
                    key: const ValueKey('home_online_live_dot'),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4ADE80).withValues(alpha: 0.85),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Icon(icon, color: enabled ? accent : Colors.white60, size: 19),
                const SizedBox(width: 5),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: enabled ? const Color(0xFFFFF8E1) : Colors.white70,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryChallengeButton(AppCustomTheme customTheme) {
    final onAccent = customTheme.onAccent;
    return GestureDetector(
      key: const ValueKey('home_start_challenge_btn'),
      onTap: () {
        unawaited(SoundService().playClick());
        unawaited(HapticService.instance.tap());
        widget.onTap();
      },
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: customTheme.buttonGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: customTheme.sovereignAccent.withValues(alpha: 0.45),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                  spreadRadius: 1.5,
                ),
                BoxShadow(
                  color: customTheme.secondaryAccent.withValues(alpha: 0.25),
                  blurRadius: 10,
                  spreadRadius: -2,
                ),
              ],
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    textDirection: TextDirection.rtl,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: onAccent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: onAccent,
                          size: getProportionateScreenWidth(24).clamp(22.0, 28.0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'ابدأ التحدي',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize:
                              getProportionateScreenWidth(19).clamp(17.0, 21.0),
                          fontWeight: FontWeight.w900,
                          color: onAccent,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AnimatedBuilder(
                animation: _shimmerController,
                builder: (context, child) {
                  return FractionallySizedBox(
                    widthFactor: 0.6,
                    heightFactor: 1.0,
                    alignment: AlignmentTween(
                      begin: const Alignment(-3.5, 0.0),
                      end: const Alignment(3.5, 0.0),
                    ).evaluate(_shimmerController),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withValues(alpha: 0.72),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.5, 1.0],
                          begin: const Alignment(-0.5, -0.5),
                          end: const Alignment(1.5, 1.5),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 24,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.38),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
