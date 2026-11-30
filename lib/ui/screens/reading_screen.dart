import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/library_model.dart';
import '../../data/models/share_card_data_model.dart';
import '../../data/services/cms_cache_service.dart';
import '../../data/services/daily_challenge_service.dart';
import '../../data/services/library_service.dart';
import '../widgets/share_action_bottom_sheet.dart';

class ReadingScreen extends StatefulWidget {
  final LibraryItem item;
  final String sectionTitle;
  final String? sectionId;
  final List<LibraryItem>? siblingItems;
  final int initialIndex;

  const ReadingScreen({
    super.key,
    required this.item,
    required this.sectionTitle,
    this.sectionId,
    this.siblingItems,
    this.initialIndex = 0,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  final ScrollController _scrollController = ScrollController();
  late List<LibraryItem> _items;
  late int _currentIndex;
  late String _activeSectionTitle;
  int _reloadSeq = 0;

  LibraryItem get _activeItem => _items[_currentIndex];

  @override
  void initState() {
    super.initState();
    final siblings = widget.siblingItems;
    if (siblings != null && siblings.isNotEmpty) {
      _items = List<LibraryItem>.from(siblings);
      _currentIndex = widget.initialIndex.clamp(0, _items.length - 1);
    } else {
      _items = [widget.item];
      _currentIndex = 0;
    }
    _activeSectionTitle = widget.sectionTitle;
    if (widget.sectionId != null && _activeItem.id.isNotEmpty) {
      CmsCacheService.instance.addListener(_onCmsUpdated);
    }
    unawaited(DailyChallengeService.instance.recordGameplayProgress(libraryReads: 1));
  }

  void _onCmsUpdated() {
    unawaited(_refreshArticleLive());
  }

  Future<void> _refreshArticleLive() async {
    final seq = ++_reloadSeq;
    final sections = await LibraryService.loadLibraryContent();
    if (!mounted || seq != _reloadSeq) return;
    final byId = <String, LibraryItem>{};
    String? updatedSecTitle;
    for (final sec in sections) {
      for (final candidate in sec.items) {
        byId[candidate.id] = candidate;
        if (candidate.id == _activeItem.id && widget.siblingItems == null) {
          updatedSecTitle = sec.title;
        }
      }
    }
    if (byId.isEmpty) return;
    setState(() {
      _items = [
        for (final prev in _items) byId[prev.id] ?? prev,
      ];
      if (updatedSecTitle != null) {
        _activeSectionTitle = updatedSecTitle;
      }
    });
  }

  void _stepTo(int nextIndex) {
    if (nextIndex < 0 || nextIndex >= _items.length) return;
    unawaited(SoundService().playPapyrusFlip());
    unawaited(HapticService.instance.tap());
    setState(() => _currentIndex = nextIndex);
    unawaited(DailyChallengeService.instance.recordGameplayProgress(libraryReads: 1));
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    if (widget.sectionId != null && widget.item.id.isNotEmpty) {
      CmsCacheService.instance.removeListener(_onCmsUpdated);
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final hasNav = _items.length > 1;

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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _activeSectionTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: accent, fontSize: 14),
                          ),
                          Text(
                            _activeItem.title,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      key: const ValueKey('reading_share_btn'),
                      onTap: () => ShareActionBottomSheet.show(
                        context,
                        ShareCardData.libraryArticle(
                          sectionTitle: _activeSectionTitle,
                          title: _activeItem.title,
                          content: _activeItem.content,
                          subtitle: _activeItem.subtitle,
                          sourceRef: _activeItem.sourceRef,
                        ),
                      ),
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
                          Icons.share_rounded,
                          color: accent,
                          size: 20,
                        ),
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
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: customTheme.readingSurface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(35),
                      topRight: Radius.circular(35),
                    ),
                    border: Border(
                      top: BorderSide(color: customTheme.borderAccent),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Icon(
                                Icons.format_quote_rounded,
                                size: 40,
                                color: accent,
                              ),
                              if (_activeItem.subtitle.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _activeItem.subtitle.trim(),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: accent.withValues(alpha: 0.9),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              Text(
                                _activeItem.content,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: customTheme.readingText,
                                  fontSize: 18,
                                  height: 1.85,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              if (_activeItem.sourceRef.trim().isNotEmpty) ...[
                                const SizedBox(height: 20),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    'المصدر: ${_activeItem.sourceRef.trim()}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 36),
                              Container(
                                width: 50,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      if (hasNav) _buildBottomPager(customTheme, accent),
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

  Widget _buildBottomPager(AppCustomTheme customTheme, Color accent) {
    final canPrev = _currentIndex > 0;
    final canNext = _currentIndex < _items.length - 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.92),
        border: Border(top: BorderSide(color: customTheme.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: canPrev ? () => _stepTo(_currentIndex - 1) : null,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  side: BorderSide(
                    color: canPrev
                        ? accent.withValues(alpha: 0.6)
                        : customTheme.borderSubtle,
                  ),
                ),
                child: const Text('السابق', maxLines: 1),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '${_currentIndex + 1} / ${_items.length}',
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: canNext ? () => _stepTo(_currentIndex + 1) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: customTheme.onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
                child: const Text('التالي', maxLines: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
