import 'package:flutter/material.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/library_model.dart';

/// Ordered sub-section bucket derived from `LibraryItem.subtitle`.
class LibrarySubSectionGroup {
  final String title;
  final List<LibraryItem> items;

  const LibrarySubSectionGroup({required this.title, required this.items});
}

/// Resolves an expressive Material icon for a library sub-section title.
IconData iconForLibrarySubSection(String title, dynamic fallbackSectionIcon) {
  if (title.contains('الصباح')) return Icons.wb_sunny_rounded;
  if (title.contains('المساء')) return Icons.nights_stay_rounded;
  if (title.contains('القرآن') || title.contains('قرآن')) {
    return Icons.menu_book_rounded;
  }
  if (title.contains('السنة') || title.contains('نبوي')) {
    return Icons.mosque_rounded;
  }
  if (title.contains('فضل')) return Icons.auto_awesome_rounded;
  if (title.contains('الصلاة')) return Icons.volunteer_activism_rounded;
  if (title.contains('النوم') || title.contains('الاستيقاظ')) {
    return Icons.bedtime_rounded;
  }
  if (title.contains('الصحابة') || title.contains('غزو')) {
    return Icons.shield_rounded;
  }
  if (title.contains('الأنبياء')) return Icons.history_edu_rounded;
  return fallbackSectionIcon is IconData
      ? fallbackSectionIcon
      : Icons.folder_special_rounded;
}

class LibrarySubSectionCard extends StatelessWidget {
  final LibrarySubSectionGroup group;
  final IconData icon;
  final Color secAccent;
  final Color accent;
  final AppCustomTheme customTheme;
  final VoidCallback onTap;

  const LibrarySubSectionCard({
    super.key,
    required this.group,
    required this.icon,
    required this.secAccent,
    required this.accent,
    required this.customTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: secAccent.withValues(alpha: 0.35)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: secAccent.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(color: secAccent.withValues(alpha: 0.45)),
          ),
          child: Icon(icon, color: secAccent, size: 22),
        ),
        title: Text(
          group.title,
          textAlign: TextAlign.right,
          style: TextStyle(
            color: customTheme.readingText,
            fontWeight: FontWeight.bold,
            fontSize: 16.5,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${group.items.length} عنصر جاهز للتصفح',
            textAlign: TextAlign.right,
            style: TextStyle(color: customTheme.textMuted, fontSize: 12.5),
          ),
        ),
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
        onTap: onTap,
      ),
    );
  }
}

class LibraryArticleCard extends StatelessWidget {
  final LibraryItem item;
  final bool showSubtitleTag;
  final Color accent;
  final AppCustomTheme customTheme;
  final VoidCallback onTap;

  const LibraryArticleCard({
    super.key,
    required this.item,
    required this.showSubtitleTag,
    required this.accent,
    required this.customTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sub = item.subtitle.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: customTheme.borderSubtle),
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
        subtitle: showSubtitleTag && sub.isNotEmpty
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
        onTap: onTap,
      ),
    );
  }
}

class LibraryViewTogglePill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final AppCustomTheme customTheme;
  final VoidCallback onTap;

  const LibraryViewTogglePill({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.customTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.22)
              : customTheme.surfaceCard.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent : customTheme.borderSubtle,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? accent : customTheme.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
