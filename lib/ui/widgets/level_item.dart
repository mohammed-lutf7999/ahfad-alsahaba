import 'package:flutter/material.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/level_model.dart';

class LevelItem extends StatefulWidget {
  final Level level;
  final VoidCallback onTap;

  const LevelItem({super.key, required this.level, required this.onTap});

  @override
  State<LevelItem> createState() => _LevelItemState();
}

class _LevelItemState extends State<LevelItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
        duration: const Duration(milliseconds: 100), vsync: this);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  List<Widget> _buildStars(AppCustomTheme customTheme) {
    return List.generate(3, (index) {
      final isActive = index < widget.level.stars;
      return Icon(
        isActive ? Icons.star_rounded : Icons.star_border_rounded,
        color: isActive
            ? customTheme.sovereignAccent
            : customTheme.textMuted.withValues(alpha: 0.45),
        size: 16,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final isComingSoon = widget.level.isComingSoon;
    final isLocked = !isComingSoon && widget.level.isLocked;
    final isCompleted = !isComingSoon && widget.level.isCompleted;

    return GestureDetector(
      onTapDown: isLocked ? null : (_) => _animationController.forward(),
      onTapUp: isLocked
          ? null
          : (_) {
              _animationController.reverse();
              widget.onTap();
            },
      onTapCancel: isLocked ? null : () => _animationController.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isLocked
                ? customTheme.surfaceCard.withValues(alpha: 0.65)
                : customTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isComingSoon
                  ? customTheme.sovereignAccent.withAlpha(170)
                  : (isCompleted
                      ? customTheme.sovereignAccent
                      : (isLocked
                          ? customTheme.borderSubtle
                          : customTheme.borderAccent)),
              width: (isCompleted || isComingSoon) ? 1.5 : 1,
            ),
            boxShadow: isLocked
                ? null
                : [
                    BoxShadow(
                      color: customTheme.sovereignAccent.withAlpha(28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                // Level Number Circle
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: isLocked
                        ? null
                        : (isComingSoon || isCompleted
                            ? customTheme.buttonGradient
                            : LinearGradient(colors: [
                                customTheme.sovereignAccent.withValues(alpha: 0.28),
                                customTheme.surfaceCard,
                              ])),
                    color: isLocked
                        ? Colors.white.withValues(alpha: 0.1)
                        : null,
                    shape: BoxShape.circle,
                    border: isLocked || isComingSoon || isCompleted
                        ? null
                        : Border.all(color: customTheme.borderAccent),
                    boxShadow: isLocked
                        ? null
                        : [
                            BoxShadow(
                              color: customTheme.sovereignAccent.withAlpha(
                                (isComingSoon || isCompleted) ? 80 : 35,
                              ),
                              blurRadius: 6,
                            ),
                          ],
                  ),
                  child: Center(
                    child: isComingSoon
                        ? Icon(Icons.hourglass_top_rounded,
                            color: customTheme.onAccent, size: 22)
                        : (isLocked
                            ? Icon(Icons.lock_rounded,
                                color: customTheme.textMuted, size: 20)
                            : (isCompleted
                                ? Icon(Icons.check_rounded,
                                    color: customTheme.onAccent, size: 24)
                                : Text(
                                    '${widget.level.levelNumber}',
                                    style: TextStyle(
                                        color: customTheme.textLight,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold),
                                  ))),
                  ),
                ),
                const SizedBox(width: 14),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.level.title,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isLocked
                              ? customTheme.textMuted.withValues(alpha: 0.7)
                              : customTheme.textLight,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (isComingSoon)
                        Text(
                          widget.level.comingSoonMessage.trim().isNotEmpty
                              ? widget.level.comingSoonMessage.trim()
                              : 'قادم قريباً بإذن الله',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: customTheme.sovereignAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            if (isCompleted) ...[
                              Row(children: _buildStars(customTheme)),
                              const SizedBox(width: 8),
                              Container(
                                width: 1,
                                height: 12,
                                color: customTheme.borderSubtle,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '${widget.level.totalQuestions} أسئلة',
                              style: TextStyle(
                                fontSize: 11,
                                color: isLocked
                                    ? customTheme.textMuted.withValues(alpha: 0.55)
                                    : customTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isComingSoon)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: customTheme.sovereignAccent.withAlpha(35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: customTheme.sovereignAccent.withAlpha(140),
                      ),
                    ),
                    child: Text(
                      'قريباً ⏳',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: customTheme.secondaryAccent,
                        height: 1.2,
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.arrow_back_ios_rounded,
                    color: isLocked
                        ? customTheme.textMuted.withValues(alpha: 0.4)
                        : customTheme.sovereignAccent,
                    size: 16,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
