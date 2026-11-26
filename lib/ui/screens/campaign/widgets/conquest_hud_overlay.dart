import 'package:flutter/material.dart';

import '../../../../data/models/conquest/conquest_models.dart';

/// Transparent `Edge-to-Edge` Top HUD + Bottom One-Handed `Thumb Zone` bar for
/// the Conquest Map (`360x800dp RTL` safe).
class ConquestHudOverlay extends StatelessWidget {
  final int coins;
  final int totalStars;
  final int maxStars;
  final int unlockedScrollsCount;
  final ConquestStage activeStage;
  final VoidCallback onBack;
  final VoidCallback onTapScrolls;
  final VoidCallback onTapPrimaryBattle;
  final VoidCallback onTapMissions;
  final VoidCallback onTapStore;

  const ConquestHudOverlay({
    super.key,
    required this.coins,
    required this.totalStars,
    required this.maxStars,
    required this.unlockedScrollsCount,
    required this.activeStage,
    required this.onBack,
    required this.onTapScrolls,
    required this.onTapPrimaryBattle,
    required this.onTapMissions,
    required this.onTapStore,
  });

  @override
  Widget build(BuildContext context) {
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
                  const Color(0xFF071A14).withValues(alpha: 0.90),
                  const Color(0xFF071A14).withValues(alpha: 0.0),
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                child: Row(
                  children: [
                    _circleButton(
                      key: const ValueKey('conquest_back_btn'),
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'رجوع',
                      onTap: onBack,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'خريطة الفتوحات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFFF8E1),
                        ),
                      ),
                    ),
                    _circleButton(
                      key: const ValueKey('conquest_scrolls_btn'),
                      icon: Icons.menu_book_rounded,
                      tooltip: 'مخطوطات الفتوحات ($unlockedScrollsCount/8)',
                      onTap: onTapScrolls,
                    ),
                    const SizedBox(width: 6),
                    _statPill(
                      icon: Icons.star_rounded,
                      iconColor: const Color(0xFFFFD700),
                      label: '$totalStars/$maxStars',
                    ),
                    const SizedBox(width: 6),
                    _statPill(
                      icon: Icons.monetization_on_rounded,
                      iconColor: const Color(0xFFFBBF24),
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
                  const Color(0xFF071A14).withValues(alpha: 0.96),
                  const Color(0xFF071A14).withValues(alpha: 0.72),
                  const Color(0xFF071A14).withValues(alpha: 0.0),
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
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: const Color(0xFF1A0F02),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            elevation: 6,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(
                                color: Color(0xFFFFE082),
                                width: 1.5,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.shield_rounded, size: 20),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'خُض المعركة (${activeStage.stageNumber})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _compactDockButton(
                      key: const ValueKey('conquest_store_btn'),
                      icon: Icons.storefront_rounded,
                      label: 'السوق',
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
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFF0E2F24).withValues(alpha: 0.88),
      shape: const CircleBorder(),
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.55),
              ),
            ),
            child: Icon(icon, color: const Color(0xFFFFF8E1), size: 18),
          ),
        ),
      ),
    );
  }

  Widget _statPill({
    required IconData icon,
    required Color iconColor,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0C261E).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 15),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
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
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        key: key,
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFF0C261E).withValues(alpha: 0.92),
          foregroundColor: const Color(0xFFFFF8E1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          side: BorderSide(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.55),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: const Color(0xFFFFD700)),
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
