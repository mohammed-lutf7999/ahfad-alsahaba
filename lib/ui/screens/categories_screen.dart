import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../core/app_routes.dart';
import '../../data/services/app_control_service.dart';
import '../../data/services/cms_cache_service.dart';
import '../../logic/game_controller.dart';
import '../../core/sound_service.dart';
import '../widgets/category_item.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late GameController _gameController;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _gameController = GameController();
    _gameController.initializeCategories();
    CmsCacheService.instance.addListener(_onCmsUpdated);

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animationController.forward();
  }

  void _onCmsUpdated() {
    if (!mounted) return;
    setState(() {
      _gameController.initializeCategories();
    });
  }

  @override
  void dispose() {
    CmsCacheService.instance.removeListener(_onCmsUpdated);
    _gameController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return Scaffold(
      backgroundColor: customTheme.deepBackground,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: customTheme.backgroundGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Title and Icon (Right - Start in RTL)
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: customTheme.buttonGradient,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: customTheme.sovereignAccent.withAlpha(80),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.category_rounded,
                              color: customTheme.onAccent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: ShaderMask(
                                shaderCallback: (bounds) => LinearGradient(
                                  colors: [
                                    customTheme.secondaryAccent,
                                    customTheme.sovereignAccent,
                                  ],
                                ).createShader(bounds),
                                child: const Text(
                                  'الأقسام',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (AppControlService.instance
                        .isFeatureEnabled('puzzle_oasis')) ...[
                      GestureDetector(
                        key: const ValueKey('categories_oasis_pill'),
                        onTap: () {
                          SoundService().playClick();
                          Navigator.pushNamed(context, AppRoutes.puzzleOasis);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: customTheme.sovereignAccent.withAlpha(45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: customTheme.sovereignAccent.withAlpha(140),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.extension_rounded,
                                color: customTheme.sovereignAccent,
                                size: 17,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'الألغاز',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: customTheme.sovereignAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],

                    // Back button (Left - End in RTL)
                    GestureDetector(
                      onTap: () {
                        unawaited(SoundService().playBack());
                        unawaited(HapticService.instance.tap());
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: customTheme.sovereignAccent.withAlpha(40),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: customTheme.sovereignAccent.withAlpha(80),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: customTheme.sovereignAccent,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Subtitle
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'اختر القسم الذي تريد اختبار معلوماتك فيه',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: customTheme.textLight.withAlpha(190),
                    fontSize: 14,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Categories grid
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(35),
                      topRight: Radius.circular(35),
                    ),
                    border: Border.all(
                      color: customTheme.borderAccent,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: customTheme.sovereignAccent.withAlpha(30),
                        blurRadius: 20,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 45,
                        height: 4,
                        decoration: BoxDecoration(
                          color: customTheme.sovereignAccent.withAlpha(110),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: GridView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                            childAspectRatio: 0.78,
                          ),
                          itemCount: _gameController.categories.length,
                          itemBuilder: (context, index) {
                            final category = _gameController.categories[index];
                            return AnimatedBuilder(
                              animation: _animationController,
                              builder: (context, child) {
                                final delay = (index * 0.06).clamp(0.0, 0.45);
                                final progress =
                                    ((_animationController.value - delay) /
                                            (1.0 - delay))
                                        .clamp(0.0, 1.0);
                                final animValue =
                                    Curves.easeOutCubic.transform(progress);
                                return Transform.translate(
                                  offset: Offset(0, 50 * (1 - animValue)),
                                  child: Opacity(opacity: animValue, child: child),
                                );
                              },
                              child: CategoryItem(
                                category: category,
                                onTap: () async {
                                  SoundService().playClick();
                                  if (category.isComingSoon) {
                                    final msg = category.comingSoonMessage.trim().isNotEmpty
                                        ? category.comingSoonMessage.trim()
                                        : 'هذا القسم قادم قريباً بإذن الله ⏳';
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            msg,
                                            style: const TextStyle(fontFamily: 'Cairo'),
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    return;
                                  }
                                  if (category.isLocked) {
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'هذا القسم مقفل مؤقتاً من الإدارة',
                                            style: TextStyle(fontFamily: 'Cairo'),
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    return;
                                  }
                                  await Navigator.pushNamed(context, AppRoutes.levels, arguments: {
                                    'categoryId': category.id,
                                    'categoryName': category.name,
                                  });
                                  if (mounted) {
                                    setState(() {
                                      _gameController.initializeCategories();
                                    });
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
