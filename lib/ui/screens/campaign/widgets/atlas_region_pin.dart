import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/conquest/conquest_models.dart';

/// Interactive 2.5D Citadel Pin rendered over the Grand Islamic Atlas for each
/// of the 10 historical chapters.
class AtlasRegionPin extends StatelessWidget {
  final ConquestChapter chapter;
  final int earnedStars;
  final bool isUnlocked;
  final bool isComingSoon;
  final bool isSelected;
  final bool isFrontier;
  final VoidCallback onTap;

  const AtlasRegionPin({
    super.key,
    required this.chapter,
    required this.earnedStars,
    required this.isUnlocked,
    required this.isComingSoon,
    required this.isSelected,
    required this.isFrontier,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final isMastered = isUnlocked && earnedStars >= chapter.maxStars;
    final accent = isUnlocked ? chapter.atlasAccentColor : const Color(0xFF64748B);

    return GestureDetector(
      key: ValueKey('atlas_region_pin_${chapter.id}'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedScale(
            duration: const Duration(milliseconds: 180),
            scale: isSelected ? 1.16 : 1.0,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (isFrontier || isSelected)
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: isSelected ? 0.34 : 0.22),
                      border: Border.all(
                        color: customTheme.sovereignAccent.withValues(alpha: 0.9),
                        width: isSelected ? 2.2 : 1.4,
                      ),
                    ),
                  ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isUnlocked
                          ? [
                              accent,
                              Color.lerp(accent, Colors.black, 0.45)!,
                            ]
                          : const [
                              Color(0xFF334155),
                              Color(0xFF1E293B),
                            ],
                    ),
                    border: Border.all(
                      color: isMastered
                          ? const Color(0xFFFFD700)
                          : isSelected
                              ? Colors.white
                              : customTheme.sovereignAccent.withValues(
                                  alpha: isUnlocked ? 0.85 : 0.35,
                                ),
                      width: isMastered || isSelected ? 2.4 : 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: isComingSoon
                        ? const Icon(
                            Icons.hourglass_top_rounded,
                            color: Color(0xFFFDE68A),
                            size: 18,
                          )
                        : !isUnlocked
                            ? const Icon(
                                Icons.lock_rounded,
                                color: Color(0xFFCBD5E1),
                                size: 17,
                              )
                            : isMastered
                                ? const Icon(
                                    Icons.workspace_premium_rounded,
                                    color: Color(0xFFFFF8E1),
                                    size: 20,
                                  )
                                : Text(
                                    '${chapter.id}',
                                    style: const TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFFFF8E1),
                                    ),
                                  ),
                  ),
                ),
                if (isUnlocked)
                  Positioned(
                    top: -7,
                    right: -10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.8),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFD700),
                            size: 10,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '$earnedStars',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFFF8E1),
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: isSelected
                  ? customTheme.sovereignAccent
                  : customTheme.deepBackground.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.85)
                    : customTheme.sovereignAccent.withValues(
                        alpha: isUnlocked ? 0.6 : 0.25,
                      ),
                width: 1,
              ),
            ),
            child: Text(
              chapter.displayAtlasName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? customTheme.onAccent
                    : isUnlocked
                        ? const Color(0xFFFFF8E1)
                        : const Color(0xFF94A3B8),
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
