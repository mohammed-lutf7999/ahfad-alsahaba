import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/library_model.dart';
import '../../data/services/cms_cache_service.dart';
import '../../data/services/library_service.dart';
import 'library/library_content_cards.dart';
import 'reading_screen.dart';

class ContentListScreen extends StatefulWidget {
  final LibrarySection section;
  final String? selectedSubSection;

  const ContentListScreen({
    super.key,
    required this.section,
    this.selectedSubSection,
  });

  @override
  State<ContentListScreen> createState() => _ContentListScreenState();
}

class _ContentListScreenState extends State<ContentListScreen> {
  static const String _uncategorizedLabel = 'متنوعات';

  late LibrarySection _activeSection;
  bool _showAllFlat = false;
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

  List<LibrarySubSectionGroup> _buildSubSections(List<LibraryItem> items) {
    final namedBuckets = <String, List<LibraryItem>>{};
    final uncategorized = <LibraryItem>[];
    for (final item in items) {
      final sub = item.subtitle.trim();
      if (sub.isEmpty) {
        uncategorized.add(item);
      } else {
        namedBuckets.putIfAbsent(sub, () => []).add(item);
      }
    }
    if (namedBuckets.isEmpty) return const [];
    return [
      for (final entry in namedBuckets.entries)
        LibrarySubSectionGroup(title: entry.key, items: entry.value),
      if (uncategorized.isNotEmpty)
        LibrarySubSectionGroup(
          title: _uncategorizedLabel,
          items: uncategorized,
        ),
    ];
  }

  List<LibraryItem> _itemsForView(List<LibrarySubSectionGroup> groups) {
    final target = widget.selectedSubSection;
    if (target == null) return _activeSection.items;
    for (final g in groups) {
      if (g.title == target) return g.items;
    }
    return const [];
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
    final subSections = _buildSubSections(_activeSection.items);
    final hasHierarchy =
        widget.selectedSubSection == null && subSections.length >= 2;
    final showingSubSections = hasHierarchy && !_showAllFlat;
    final displayItems = _itemsForView(subSections);
    final headerTitle = widget.selectedSubSection ?? _activeSection.title;

    return Scaffold(
      backgroundColor: customTheme.deepBackground,
      body: Container(
        decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, customTheme, accent, headerTitle),
              if (hasHierarchy)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: LibraryViewTogglePill(
                          label: 'الأقسام الفرعية (${subSections.length})',
                          selected: !_showAllFlat,
                          accent: accent,
                          customTheme: customTheme,
                          onTap: () {
                            if (!_showAllFlat) return;
                            unawaited(HapticService.instance.tap());
                            setState(() => _showAllFlat = false);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LibraryViewTogglePill(
                          label: 'عرض الكل (${_activeSection.items.length})',
                          selected: _showAllFlat,
                          accent: accent,
                          customTheme: customTheme,
                          onTap: () {
                            if (_showAllFlat) return;
                            unawaited(HapticService.instance.tap());
                            setState(() => _showAllFlat = true);
                          },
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
                  child: showingSubSections
                      ? _buildSubSectionsList(
                          context,
                          customTheme,
                          accent,
                          subSections,
                        )
                      : _buildItemsList(
                          context,
                          customTheme,
                          accent,
                          displayItems,
                          headerTitle,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppCustomTheme customTheme,
    Color accent,
    String headerTitle,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (widget.selectedSubSection != null)
                  Text(
                    _activeSection.title,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: customTheme.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(
                  headerTitle,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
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
                border: Border.all(color: accent.withValues(alpha: 0.4)),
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
    );
  }

  Widget _buildSubSectionsList(
    BuildContext context,
    AppCustomTheme customTheme,
    Color accent,
    List<LibrarySubSectionGroup> subSections,
  ) {
    final secAccent = _activeSection.accentColor ?? accent;
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: subSections.length,
      itemBuilder: (context, index) {
        final group = subSections[index];
        return LibrarySubSectionCard(
          group: group,
          icon: iconForLibrarySubSection(group.title, _activeSection.icon),
          secAccent: secAccent,
          accent: accent,
          customTheme: customTheme,
          onTap: () {
            unawaited(SoundService().playPapyrusFlip());
            unawaited(HapticService.instance.tap());
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ContentListScreen(
                  section: _activeSection,
                  selectedSubSection: group.title,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildItemsList(
    BuildContext context,
    AppCustomTheme customTheme,
    Color accent,
    List<LibraryItem> items,
    String readerSectionTitle,
  ) {
    if (items.isEmpty) {
      return Center(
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
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return LibraryArticleCard(
          item: item,
          showSubtitleTag: widget.selectedSubSection == null,
          accent: accent,
          customTheme: customTheme,
          onTap: () {
            unawaited(SoundService().playPapyrusFlip());
            unawaited(HapticService.instance.tap());
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ReadingScreen(
                  item: item,
                  sectionTitle: readerSectionTitle,
                  sectionId: _activeSection.id,
                  siblingItems: items,
                  initialIndex: index,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
