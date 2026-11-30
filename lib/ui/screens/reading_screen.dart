import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/haptic_service.dart';
import '../../core/sound_service.dart';
import '../../core/theme/app_custom_theme.dart';
import '../../data/models/library_model.dart';
import '../../data/services/cms_cache_service.dart';
import '../../data/services/library_service.dart';

class ReadingScreen extends StatefulWidget {
  final LibraryItem item;
  final String sectionTitle;
  final String? sectionId;

  const ReadingScreen({
    super.key,
    required this.item,
    required this.sectionTitle,
    this.sectionId,
  });

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  late LibraryItem _activeItem;
  late String _activeSectionTitle;
  int _reloadSeq = 0;

  @override
  void initState() {
    super.initState();
    _activeItem = widget.item;
    _activeSectionTitle = widget.sectionTitle;
    if (widget.sectionId != null && widget.item.id.isNotEmpty) {
      CmsCacheService.instance.addListener(_onCmsUpdated);
    }
  }

  void _onCmsUpdated() {
    unawaited(_refreshArticleLive());
  }

  Future<void> _refreshArticleLive() async {
    final seq = ++_reloadSeq;
    final sections = await LibraryService.loadLibraryContent();
    if (!mounted || seq != _reloadSeq) return;
    for (final sec in sections) {
      for (final candidate in sec.items) {
        if (candidate.id == widget.item.id) {
          setState(() {
            _activeItem = candidate;
            _activeSectionTitle = sec.title;
          });
          return;
        }
      }
    }
  }

  @override
  void dispose() {
    if (widget.sectionId != null && widget.item.id.isNotEmpty) {
      CmsCacheService.instance.removeListener(_onCmsUpdated);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;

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
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(24),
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
                  child: SingleChildScrollView(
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
                        const SizedBox(height: 40),
                        Container(
                          width: 50,
                          height: 4,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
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
