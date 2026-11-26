import 'package:flutter/material.dart';

import '../../../../data/models/conquest/conquest_chapters_catalog.dart';
import '../../../../data/models/conquest/conquest_models.dart';

/// Compact RTL modal bottom sheet allowing players to browse and read all 8
/// Historical Conquest Scrolls unlocked from Boss 5 & Boss 10 victories.
class ConquestScrollsSheet extends StatefulWidget {
  final Set<String> unlockedScrollIds;

  const ConquestScrollsSheet({
    super.key,
    required this.unlockedScrollIds,
  });

  @override
  State<ConquestScrollsSheet> createState() => _ConquestScrollsSheetState();
}

class _ConquestScrollsSheetState extends State<ConquestScrollsSheet> {
  String? _expandedScrollId;

  List<({ConquestChapter chapter, ConquestStage stage})> _collectAllScrolls() {
    final items = <({ConquestChapter chapter, ConquestStage stage})>[];
    for (final chapter in ConquestChaptersCatalog.chapters) {
      for (final stage in chapter.stages) {
        if (stage.bossScrollId != null && stage.bossScrollTitle != null) {
          items.add((chapter: chapter, stage: stage));
        }
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final scrolls = _collectAllScrolls();
    final unlockedCount = scrolls
        .where((e) => widget.unlockedScrollIds.contains(e.stage.bossScrollId))
        .length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.80,
        ),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E2F24), Color(0xFF071A14)],
          ),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: Color(0xFFD4AF37), width: 1.8),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: Color(0xFFFFD700),
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'مخطوطات الفتوحات التاريخية',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFFF8E1),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14532D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        '$unlockedCount / ${scrolls.length}',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFFD700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0x33D4AF37), height: 1),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: scrolls.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = scrolls[index];
                    final scrollId = entry.stage.bossScrollId!;
                    final isUnlocked =
                        widget.unlockedScrollIds.contains(scrollId);
                    final isExpanded =
                        isUnlocked && _expandedScrollId == scrollId;

                    return _buildScrollCard(
                      chapter: entry.chapter,
                      stage: entry.stage,
                      scrollId: scrollId,
                      isUnlocked: isUnlocked,
                      isExpanded: isExpanded,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScrollCard({
    required ConquestChapter chapter,
    required ConquestStage stage,
    required String scrollId,
    required bool isUnlocked,
    required bool isExpanded,
  }) {
    return Material(
      color: isUnlocked
          ? const Color(0xFF123B2D)
          : const Color(0xFF0A1F18).withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('conquest_scroll_$scrollId'),
        borderRadius: BorderRadius.circular(16),
        onTap: isUnlocked
            ? () => setState(
                  () => _expandedScrollId = isExpanded ? null : scrollId,
                )
            : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isUnlocked
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isUnlocked
                        ? Icons.auto_stories_rounded
                        : Icons.lock_outline_rounded,
                    color: isUnlocked
                        ? const Color(0xFFFFD700)
                        : const Color(0xFF94A3B8),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      stage.bossScrollTitle!,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: isUnlocked
                            ? const Color(0xFFFFF8E1)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                  if (isUnlocked)
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFFFDE68A),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isUnlocked
                    ? 'الفصل ${chapter.id} • ${stage.title} (${stage.hijriDate})'
                    : '🔒 تُفتح بالانتصار في ${stage.title} (الفصل ${chapter.id} — المرحلة ${stage.stageNumber})',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  color: isUnlocked
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFF94A3B8),
                ),
              ),
              if (isExpanded) ...[
                const Divider(color: Color(0x33D4AF37), height: 18),
                Text(
                  stage.fullStory,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    height: 1.7,
                    color: Color(0xFFF1F5F9),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
