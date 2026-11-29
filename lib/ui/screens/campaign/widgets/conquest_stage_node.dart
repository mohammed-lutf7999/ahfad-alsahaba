import 'package:flutter/material.dart';
import '../../../../data/models/conquest/conquest_models.dart';

/// Interactive 2.5D stage node placed along the chapter's S-Curve caravan road.
///
/// Renders:
/// - Elevated circular stone/gold pedestal with stage number (`1..10`)
/// - Active emerald-gold pulsing beacon on the current frontier stage
/// - Royal Boss Shield (`icon_boss_shield.webp`) above Boss stages (`5, 10`)
/// - Flanking 2.5D Citadel landmark (`icon_citadel_25d.webp`) on landmark stages
/// - Floating tappable Treasure Chest (`icon_treasure_chest.webp`) on `4, 7, 10`
/// - Earned stars (`1..3`) or Locked / `قريباً ⏳` badge.
class ConquestStageNode extends StatelessWidget {
  final ConquestStage stage;
  final int stars;
  final bool isUnlocked;
  final bool isActiveFrontier;
  final bool isComingSoon;
  final bool isChestClaimed;
  final double pulseValue;
  final VoidCallback onTapStage;
  final VoidCallback? onTapChest;

  const ConquestStageNode({
    super.key,
    required this.stage,
    required this.stars,
    required this.isUnlocked,
    required this.isActiveFrontier,
    required this.isComingSoon,
    required this.isChestClaimed,
    required this.pulseValue,
    required this.onTapStage,
    this.onTapChest,
  });

  bool get _canClaimChest => stage.hasChest && stars >= 1 && !isChestClaimed;

  @override
  Widget build(BuildContext context) {
    final isBoss = stage.isBoss;
    final diameter = isBoss ? 54.0 : 46.0;

    return SizedBox(
      width: 138,
      height: isBoss ? 118 : 102,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Optional flanking 2.5D citadel landmark icon
          if (stage.isLandmark)
            Positioned(
              right: -2,
              top: 14,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/images/conquest/icon_citadel_25d.webp',
                  width: 36,
                  height: 36,
                  cacheWidth: 128,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),

          // Active frontier animated pulse ring
          if (isActiveFrontier && isUnlocked && !isComingSoon)
            Transform.scale(
              scale: 1.05 + (pulseValue * 0.28),
              child: Container(
                width: diameter + 18,
                height: diameter + 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF4ADE80)
                        .withValues(alpha: (0.85 - pulseValue * 0.65).clamp(0.1, 0.9)),
                    width: 3.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4ADE80).withValues(alpha: 0.35),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),

          // Main interactive stage pedestal
          GestureDetector(
            key: ValueKey('conquest_node_${stage.chapterId}_${stage.stageNumber}'),
            onTap: onTapStage,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isBoss)
                  Transform.translate(
                    offset: const Offset(0, 5),
                    child: Image.asset(
                      'assets/images/conquest/icon_boss_shield.webp',
                      width: 30,
                      height: 30,
                      cacheWidth: 128,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.shield_rounded,
                        color: Color(0xFFD4AF37),
                        size: 24,
                      ),
                    ),
                  ),
                _buildPedestal(diameter),
                const SizedBox(height: 2),
                _buildBottomIndicator(),
              ],
            ),
          ),

          // Side-flanking Treasure Chest (`4 / 7 / 10`) positioned beside the
          // pedestal so it NEVER collides with the stage directly above it.
          if (stage.hasChest)
            Positioned(
              left: 0,
              top: isBoss ? 34 : 24,
              child: GestureDetector(
                key: ValueKey(
                  'conquest_chest_${stage.chapterId}_${stage.stageNumber}',
                ),
                onTap: onTapChest ?? onTapStage,
                child: _buildChestBadge(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPedestal(double diameter) {
    final completed = stars >= 1;
    final List<Color> gradientColors;
    final Color borderColor;

    if (isComingSoon) {
      gradientColors = const [Color(0xFF475569), Color(0xFF1E293B)];
      borderColor = const Color(0xFF94A3B8);
    } else if (!isUnlocked) {
      gradientColors = const [Color(0xFF3F3832), Color(0xFF231F1C)];
      borderColor = const Color(0xFF786B5E);
    } else if (stage.isBoss) {
      gradientColors = completed
          ? const [Color(0xFFFFD54F), Color(0xFFB45309)]
          : const [Color(0xFF991B1B), Color(0xFF450A0A)];
      borderColor = const Color(0xFFFFD700);
    } else if (completed) {
      gradientColors = const [Color(0xFFFDE68A), Color(0xFFD97706)];
      borderColor = const Color(0xFFFFF7D6);
    } else {
      gradientColors = const [Color(0xFF0F766E), Color(0xFF064E3B)];
      borderColor = const Color(0xFF6EE7B7);
    }

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        border: Border.all(color: borderColor, width: stage.isBoss ? 3.0 : 2.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 8,
            offset: const Offset(0, 5),
          ),
          if (isActiveFrontier && isUnlocked)
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.45),
              blurRadius: 12,
            ),
        ],
      ),
      child: Center(
        child: isComingSoon
            ? const Icon(Icons.hourglass_top_rounded,
                color: Color(0xFFE2E8F0), size: 20)
            : !isUnlocked
                ? const Icon(Icons.lock_rounded,
                    color: Color(0xFFA8A29E), size: 20)
                : Text(
                    '${stage.stageNumber}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: stage.isBoss ? 20 : 17,
                      fontWeight: FontWeight.w900,
                      color: completed && !stage.isBoss
                          ? const Color(0xFF291802)
                          : Colors.white,
                    ),
                  ),
      ),
    );
  }

  Widget _buildBottomIndicator() {
    if (isComingSoon) {
      return _pill('قريباً ⏳', const Color(0xFF334155), const Color(0xFFFDE68A));
    }
    if (!isUnlocked) {
      return _pill(
        stage.isBoss ? 'معركة فاصلة' : 'مغلق',
        const Color(0xFF1F1B18).withValues(alpha: 0.85),
        const Color(0xFFD6D3D1),
      );
    }
    if (stars > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF0A1914).withValues(alpha: 0.84),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final filled = i < stars;
            return Icon(
              filled ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 13,
              color: filled
                  ? const Color(0xFFFFD700)
                  : Colors.white.withValues(alpha: 0.35),
            );
          }),
        ),
      );
    }

    return _pill(
      stage.isBoss ? '⚔️ زعيم ${stage.stageNumber}' : 'مرحلة ${stage.stageNumber}',
      const Color(0xFF064E3B).withValues(alpha: 0.92),
      const Color(0xFFFEF3C7),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.2,
        ),
      ),
    );
  }

  Widget _buildChestBadge() {
    return Transform.scale(
      scale: _canClaimChest ? (1.0 + pulseValue * 0.14) : 1.0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Opacity(
                opacity: isChestClaimed ? 0.55 : 1.0,
                child: Image.asset(
                  'assets/images/conquest/icon_treasure_chest.webp',
                  width: 34,
                  height: 34,
                  cacheWidth: 128,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.card_giftcard_rounded,
                    color: Color(0xFFFFD700),
                    size: 26,
                  ),
                ),
              ),
              if (isChestClaimed)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, size: 10, color: Colors.white),
                  ),
                ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: _canClaimChest
                  ? const Color(0xFFD97706)
                  : const Color(0xFF1C1917).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isChestClaimed ? 'تم' : '+${stage.chestCoins}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
