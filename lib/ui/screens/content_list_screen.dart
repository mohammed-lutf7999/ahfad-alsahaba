import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/library_model.dart';
import '../../data/services/cms_cache_service.dart';
import '../../data/services/library_service.dart';
import 'reading_screen.dart';

class ContentListScreen extends StatefulWidget {
  final LibrarySection section;

  const ContentListScreen({super.key, required this.section});

  @override
  State<ContentListScreen> createState() => _ContentListScreenState();
}

class _ContentListScreenState extends State<ContentListScreen> {
  late LibrarySection _activeSection;
  int _reloadSeq = 0;

  @override
  void initState() {
    super.initState();
    _activeSection = widget.section;
    CmsCacheService.instance.addListener(_onCmsUpdated);
  }

  void _onCmsUpdated() {
    unawaited(_refreshSectionLive());
  }

  Future<void> _refreshSectionLive() async {
    final seq = ++_reloadSeq;
    final sections = await LibraryService.loadLibraryContent();
    if (!mounted || seq != _reloadSeq) return;
    final updated = sections.cast<LibrarySection?>().firstWhere(
          (s) => s?.id == widget.section.id,
          orElse: () => null,
        );
    setState(() {
      if (updated != null) {
        _activeSection = updated;
      } else {
        _activeSection = LibrarySection(
          id: _activeSection.id,
          title: _activeSection.title,
          icon: _activeSection.icon,
          items: const [],
          accentColor: _activeSection.accentColor,
          sortOrder: _activeSection.sortOrder,
          isVisible: false,
        );
      }
    });
  }

  @override
  void dispose() {
    CmsCacheService.instance.removeListener(_onCmsUpdated);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final items = _activeSection.items;

    return Scaffold(
      backgroundColor: customTheme.deepBackground,
      body: Container(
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
                      child: Text(
                        _activeSection.title,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: accent,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () {
                        unawaited(SoundService().playBack());
                        unawaited(HapticService.instance.tap());
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                          ),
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
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: customTheme.readingSurface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                    border: Border(
                      top: BorderSide(color: customTheme.borderSubtle),
                    ),
                  ),
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'لا يوجد محتوى متاح في هذا القسم حالياً',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: customTheme.textMuted,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final sub = item.subtitle.trim();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: customTheme.surfaceCard
                                    .withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(15),
                                border:
                                    Border.all(color: customTheme.borderSubtle),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                                title: Text(
                                  item.title,
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: customTheme.readingText,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                subtitle: sub.isNotEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          sub,
                                          textAlign: TextAlign.right,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: accent.withValues(alpha: 0.85),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      )
                                    : null,
                                trailing: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 14,
                                    color: accent,
                                  ),
                                ),
                                onTap: () {
                                  unawaited(SoundService().playPapyrusFlip());
                                  unawaited(HapticService.instance.tap());
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ReadingScreen(
                                        item: item,
                                        sectionTitle: _activeSection.title,
                                        sectionId: _activeSection.id,
                                      ),
                                    ),
                                  );
                                },
                              ),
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
