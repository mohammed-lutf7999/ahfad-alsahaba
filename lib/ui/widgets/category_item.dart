import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/category_model.dart';

class CategoryItem extends StatefulWidget {
  final Category category;
  final VoidCallback onTap;

  const CategoryItem({super.key, required this.category, required this.onTap});

  @override
  State<CategoryItem> createState() => _CategoryItemState();
}

class _CategoryItemState extends State<CategoryItem> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(duration: const Duration(milliseconds: 150), vsync: this);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final bool isComingSoon = widget.category.isComingSoon;
    final bool isLocked = !isComingSoon && widget.category.isLocked;
    final bool isRestricted = isComingSoon || isLocked;
    final int unlocked =
        widget.category.unlockedLevels.clamp(0, widget.category.totalLevels);
    final int locked =
        (widget.category.totalLevels - unlocked).clamp(0, widget.category.totalLevels);

    return GestureDetector(
      onTapDown: isLocked ? null : (_) => _animationController.forward(),
      onTapUp: (_) {
        if (!isLocked) {
          _animationController.reverse();
        }
        widget.onTap();
      },
      onTapCancel: isLocked ? null : () => _animationController.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Opacity(
          opacity: isLocked ? 0.68 : (isComingSoon ? 0.92 : 1.0),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isComingSoon
                    ? [
                        customTheme.surfaceElevated,
                        customTheme.deepBackground,
                      ]
                    : (isLocked
                        ? [
                            customTheme.surfaceElevated.withValues(alpha: 0.72),
                            customTheme.deepBackground,
                          ]
                        : [
                            customTheme.surfaceElevated,
                            customTheme.deepBackground,
                          ]),
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isComingSoon
                    ? customTheme.sovereignAccent.withValues(alpha: 0.72)
                    : (isLocked
                        ? customTheme.borderSubtle
                        : customTheme.borderAccent),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isLocked
                          ? Colors.black
                          : customTheme.sovereignAccent)
                      .withAlpha(40),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -20,
                  top: -20,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isLocked
                              ? Colors.white
                              : customTheme.sovereignAccent)
                          .withAlpha(22),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: isRestricted
                              ? null
                              : customTheme.buttonGradient,
                          color: isComingSoon
                              ? customTheme.sovereignAccent
                                  .withValues(alpha: 0.2)
                              : (isLocked
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : null),
                          shape: BoxShape.circle,
                          boxShadow: isRestricted
                              ? null
                              : [
                                  BoxShadow(
                                    color: customTheme.sovereignAccent
                                        .withAlpha(80),
                                    blurRadius: 8,
                                  ),
                                ],
                        ),
                        child: Icon(
                          isComingSoon
                              ? Icons.hourglass_top_rounded
                              : (isLocked
                                  ? Icons.lock_rounded
                                  : widget.category.icon),
                          color: isComingSoon
                              ? customTheme.secondaryAccent
                              : (isLocked
                                  ? Colors.white70
                                  : customTheme.onAccent),
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.category.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: customTheme.textLight,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      if (isComingSoon)
                        _buildStatusChip(
                          Icons.hourglass_top_rounded,
                          'قريباً ⏳',
                          customTheme.secondaryAccent,
                        )
                      else if (isLocked)
                        _buildStatusChip(
                          Icons.lock_rounded,
                          'مقفل مؤقتاً',
                          Colors.amberAccent,
                        )
                      else ...[
                        // Progress Info
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildStatusChip(
                              Icons.lock_open_rounded,
                              '$unlocked',
                              AppTheme.successColor,
                            ),
                            _buildStatusChip(
                              Icons.lock_rounded,
                              '$locked',
                              Colors.white.withAlpha(150),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: widget.category.progressPercentage,
                            backgroundColor: Colors.white.withAlpha(30),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              customTheme.sovereignAccent,
                            ),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.black.withAlpha(40), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
