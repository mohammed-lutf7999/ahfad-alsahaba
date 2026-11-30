import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/library_model.dart';
import '../../data/services/app_control_service.dart';
import '../../data/services/cms_cache_service.dart';
import '../../data/services/library_service.dart';
import 'content_list_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late Future<List<LibrarySection>> _libraryData;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _libraryData = LibraryService.loadLibraryContent();
    CmsCacheService.instance.addListener(_reloadLibrary);
    final serverCmsVer = AppControlService.instance.snapshot.cmsVersion;
    unawaited(
      CmsCacheService.instance.syncIfNeeded(
        serverCmsVersion: serverCmsVer > 0 ? serverCmsVer : 1,
      ),
    );
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animationController.forward();
  }

  void _reloadLibrary() {
    if (!mounted) return;
    setState(() {
      _libraryData = LibraryService.loadLibraryContent();
    });
  }

  @override
  void dispose() {
    CmsCacheService.instance.removeListener(_reloadLibrary);
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;

    return Scaffold(
      backgroundColor: customTheme.deepBackground,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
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
                                  color: accent.withAlpha(80),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.library_books_rounded,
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
                                  colors: [customTheme.secondaryAccent, accent],
                                ).createShader(bounds),
                                child: const Text(
                                  'مكتبة الأحفاد',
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
                    GestureDetector(
                      onTap: () {
                        unawaited(SoundService().playBack());
                        unawaited(HapticService.instance.tap());
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: accent.withAlpha(40),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: accent.withAlpha(80)),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: accent,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'واحة المعرفة والإيمان',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: customTheme.readingSurface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(35),
                      topRight: Radius.circular(35),
                    ),
                    border: Border.all(
                      color: accent.withAlpha(70),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withAlpha(24),
                        blurRadius: 20,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: FutureBuilder<List<LibrarySection>>(
                    future: _libraryData,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: CircularProgressIndicator(color: accent),
                        );
                      } else if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'خطأ في تحميل المكتبة',
                            style: TextStyle(color: customTheme.readingText),
                          ),
                        );
                      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return Center(
                          child: Text(
                            'لا يوجد محتوى حالياً',
                            style: TextStyle(color: customTheme.readingText),
                          ),
                        );
                      }

                      return GridView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.85,
                        ),
                        itemCount: snapshot.data!.length,
                        itemBuilder: (context, index) {
                          final section = snapshot.data![index];
                          return AnimatedBuilder(
                            animation: _animationController,
                            builder: (context, child) {
                              final delay = (index * 0.06).clamp(0.0, 0.55);
                              final progress =
                                  ((_animationController.value - delay) /
                                          (1.0 - delay))
                                      .clamp(0.0, 1.0);
                              final animValue =
                                  Curves.easeOutCubic.transform(progress);
                              return Transform.translate(
                                offset: Offset(0, 50 * (1 - animValue)),
                                child: Opacity(
                                  opacity: animValue,
                                  child: child,
                                ),
                              );
                            },
                            child: _LibrarySectionCard(
                              section: section,
                              customTheme: customTheme,
                              onTap: () {
                                unawaited(SoundService().playPapyrusFlip());
                                unawaited(HapticService.instance.tap());
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        ContentListScreen(section: section),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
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

class _LibrarySectionCard extends StatelessWidget {
  final LibrarySection section;
  final AppCustomTheme customTheme;
  final VoidCallback onTap;

  const _LibrarySectionCard({
    required this.section,
    required this.customTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = customTheme.sovereignAccent;
    final iconAccent = section.accentColor ?? accent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: customTheme.surfaceCard.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.38)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: customTheme.backgroundGradient,
                border: Border.all(color: iconAccent.withValues(alpha: 0.65)),
              ),
              child: Icon(section.icon, color: iconAccent, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              section.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: customTheme.readingText,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${section.items.length} عنصر',
              style: TextStyle(color: customTheme.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
