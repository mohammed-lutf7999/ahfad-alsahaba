import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/cms_models.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../../data/services/conquest/conquest_campaign_service.dart';

/// Top header bar for `GrandIslamicAtlasScreen` (`360dp RTL` zero-overflow).
class AtlasTopHeaderBar extends StatelessWidget {
  final int totalStars;
  final int maxStars;
  final int unlockedCount;
  final int totalChapters;
  final VoidCallback onBack;

  const AtlasTopHeaderBar({
    super.key,
    required this.totalStars,
    required this.maxStars,
    required this.unlockedCount,
    required this.totalChapters,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.96),
        border: Border(
          bottom: BorderSide(
            color: customTheme.sovereignAccent.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('atlas_back_btn'),
            onPressed: onBack,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Color(0xFFFFF8E1),
              size: 18,
            ),
            visualDensity: VisualDensity.compact,
            tooltip: 'رجوع',
          ),
          const Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'أطلس الفتوحات الإسلامي الكبير',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFFF8E1),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _statBadge(
            customTheme: customTheme,
            icon: Icons.public_rounded,
            label: '$unlockedCount/$totalChapters',
          ),
          const SizedBox(width: 5),
          _statBadge(
            customTheme: customTheme,
            icon: Icons.star_rounded,
            iconColor: const Color(0xFFFFD700),
            label: '$totalStars/$maxStars',
          ),
        ],
      ),
    );
  }

  Widget _statBadge({
    required AppCustomTheme customTheme,
    required IconData icon,
    Color? iconColor,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: customTheme.deepBackground.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: customTheme.sovereignAccent.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor ?? customTheme.sovereignAccent),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFFF8E1),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal quick-jump chapter chips across all 10 Atlas regions.
class AtlasRegionRibbon extends StatelessWidget {
  final List<ConquestChapter> chapters;
  final Set<int> unlockedIds;
  final int selectedChapterId;
  final ValueChanged<int> onSelectChapter;

  const AtlasRegionRibbon({
    super.key,
    required this.chapters,
    required this.unlockedIds,
    required this.selectedChapterId,
    required this.onSelectChapter,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: chapters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, index) {
          final ch = chapters[index];
          final isSelected = ch.id == selectedChapterId;
          final unlocked = unlockedIds.contains(ch.id);
          return ChoiceChip(
            key: ValueKey('atlas_chip_${ch.id}'),
            selected: isSelected,
            onSelected: (_) => onSelectChapter(ch.id),
            showCheckmark: false,
            backgroundColor: customTheme.surfaceCard.withValues(alpha: 0.85),
            selectedColor: customTheme.sovereignAccent,
            side: BorderSide(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.7)
                  : customTheme.sovereignAccent.withValues(
                      alpha: unlocked ? 0.5 : 0.2,
                    ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            label: Text(
              '${ch.id}. ${ch.displayAtlasName}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? customTheme.onAccent
                    : unlocked
                        ? const Color(0xFFFFF8E1)
                        : const Color(0xFF94A3B8),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bottom selected-region briefing card with 1-tap jump to the chapter canvas.
class AtlasSelectedChapterCard extends StatelessWidget {
  final ConquestChapter chapter;
  final bool isUnlocked;
  final VoidCallback onEnterChapter;

  const AtlasSelectedChapterCard({
    super.key,
    required this.chapter,
    required this.isUnlocked,
    required this.onEnterChapter,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final service = ConquestCampaignService.instance;
    final earnedStars = service.progress.starsInChapter(chapter.id);
    final isComingSoon =
        service.getChapterAvailability(chapter.id) ==
            CategoryAvailabilityStatus.comingSoon;
    final remaining = service.starsRemainingToUnlockChapter(chapter.id);
    final lockNote = isComingSoon
        ? service.getChapterComingSoonMessage(chapter.id)
        : remaining > 0
            ? '🔒 أكمل الزعيم 10 واجمع $remaining ★ إضافية في الفصل ${chapter.id - 1}'
            : '🔒 أكمل المعركة الفاصلة (10) في الفصل ${chapter.id - 1} لفتح هذا الإقليم';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.98),
        border: Border(
          top: BorderSide(
            color: customTheme.sovereignAccent.withValues(alpha: 0.65),
            width: 1.5,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: chapter.atlasAccentColor.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: chapter.atlasAccentColor),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${chapter.id}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: chapter.atlasAccentColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFFF8E1),
                      ),
                    ),
                    Text(
                      '${chapter.hijriSpan} • ${chapter.stages.length} مراحل • $earnedStars/${chapter.maxStars} ★',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: customTheme.sovereignAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isUnlocked ? chapter.subtitle : lockNote,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.4,
              color: isUnlocked
                  ? const Color(0xFFE2E8F0)
                  : const Color(0xFFFDE68A),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              key: ValueKey('atlas_enter_chapter_${chapter.id}'),
              onPressed: onEnterChapter,
              icon: Icon(
                isUnlocked ? Icons.explore_rounded : Icons.visibility_rounded,
                size: 18,
              ),
              label: Text(
                isUnlocked
                    ? 'انطلق إلى الفصل ${chapter.id}: ${chapter.displayAtlasName}'
                    : 'استعراض الفصل ${chapter.id} على الخريطة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isUnlocked
                    ? customTheme.sovereignAccent
                    : customTheme.deepBackground,
                foregroundColor: isUnlocked
                    ? customTheme.onAccent
                    : const Color(0xFFFFF8E1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: customTheme.sovereignAccent.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
