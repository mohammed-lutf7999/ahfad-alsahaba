import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../widgets/royal_coin_icon.dart';

/// Transparent `Edge-to-Edge` Top HUD + Bottom One-Handed `Thumb Zone` bar for
/// the Conquest Map (`360x800dp RTL` safe, harmonized with `AppCustomTheme`).
class ConquestHudOverlay extends StatelessWidget {
  final int coins;
  final int totalStars;
  final int maxStars;
  final int unlockedScrollsCount;
  final int totalScrollsCount;
  final ConquestStage activeStage;
  final VoidCallback onBack;
  final VoidCallback onTapScrolls;
  final VoidCallback? onTapAtlas;
  final VoidCallback onTapPrimaryBattle;
  final VoidCallback onTapMissions;
  final VoidCallback onTapStore;

  const ConquestHudOverlay({
    super.key,
    required this.coins,
    required this.totalStars,
    required this.maxStars,
    required this.unlockedScrollsCount,
    this.totalScrollsCount = 20,
    required this.activeStage,
    required this.onBack,
    required this.onTapScrolls,
    this.onTapAtlas,
    required this.onTapPrimaryBattle,
    required this.onTapMissions,
    required this.onTapStore,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final hudBg = customTheme.deepBackground;
    final accent = customTheme.sovereignAccent;

    return Stack(
      children: [
        // Top Transparent Edge-to-Edge HUD
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  hudBg.withValues(alpha: 0.92),
                  hudBg.withValues(alpha: 0.0),
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
                child: Row(
                  children: [
                    _circleButton(
                      key: const ValueKey('conquest_back_btn'),
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'رجوع',
                      customTheme: customTheme,
                      onTap: onBack,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            'خريطة الفتوحات',
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFFF8E1),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (onTapAtlas != null) ...[
                      _circleButton(
                        key: const ValueKey('conquest_atlas_btn'),
                        icon: Icons.public_rounded,
                        tooltip: 'أطلس الفتوحات الإسلامي الكبير',
                        customTheme: customTheme,
                        onTap: onTapAtlas!,
                      ),
                      const SizedBox(width: 5),
                    ],
                    _circleButton(
                      key: const ValueKey('conquest_scrolls_btn'),
                      icon: Icons.menu_book_rounded,
                      tooltip:
                          'مخطوطات الفتوحات ($unlockedScrollsCount/$totalScrollsCount)',
                      customTheme: customTheme,
                      onTap: onTapScrolls,
                    ),
                    const SizedBox(width: 5),
                    _statPill(
                      customTheme: customTheme,
                      leading: const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFD700),
                        size: 14,
                      ),
                      label: '$totalStars/$maxStars',
                    ),
                    const SizedBox(width: 5),
                    _statPill(
                      customTheme: customTheme,
                      leading: const RoyalCoinIcon(size: 14),
                      label: '$coins',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Bottom One-Handed Thumb Zone Action Dock
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  hudBg.withValues(alpha: 0.96),
                  hudBg.withValues(alpha: 0.72),
                  hudBg.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.65, 1.0],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                child: Row(
                  children: [
                    _compactDockButton(
                      key: const ValueKey('conquest_missions_btn'),
                      icon: Icons.emoji_events_rounded,
                      label: 'المهام',
                      customTheme: customTheme,
                      onTap: onTapMissions,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          key: const ValueKey('conquest_primary_battle_btn'),
                          onPressed: onTapPrimaryBattle,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: customTheme.onAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            elevation: 6,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.5),
                                width: 1.3,
                              ),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.shield_rounded, size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  'خُض المعركة (${activeStage.stageNumber})',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _compactDockButton(
                      key: const ValueKey('conquest_store_btn'),
                      icon: Icons.storefront_rounded,
                      label: 'السوق',
                      customTheme: customTheme,
                      onTap: onTapStore,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _circleButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required AppCustomTheme customTheme,
    required VoidCallback onTap,
  }) {
    return Material(
      color: customTheme.surfaceCard.withValues(alpha: 0.90),
      shape: const CircleBorder(),
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: customTheme.sovereignAccent.withValues(alpha: 0.58),
              ),
            ),
            child: Icon(icon, color: const Color(0xFFFFF8E1), size: 17),
          ),
        ),
      ),
    );
  }

  Widget _statPill({
    required AppCustomTheme customTheme,
    required Widget leading,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: customTheme.sovereignAccent.withValues(alpha: 0.48),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFFF8E1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDockButton({
    Key? key,
    required IconData icon,
    required String label,
    required AppCustomTheme customTheme,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        key: key,
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: customTheme.surfaceCard.withValues(alpha: 0.92),
          foregroundColor: const Color(0xFFFFF8E1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          side: BorderSide(
            color: customTheme.sovereignAccent.withValues(alpha: 0.55),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: customTheme.sovereignAccent),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
