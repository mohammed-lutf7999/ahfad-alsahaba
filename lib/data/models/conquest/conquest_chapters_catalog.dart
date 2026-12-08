import 'conquest_chapters_ch1_to_ch4.dart';
import 'conquest_chapters_ch5_to_ch7.dart';
import 'conquest_chapters_ch8_to_ch10.dart';
import 'conquest_models.dart';

/// Canonical catalog of all 10 historical Conquest Campaign Chapters (100 Stages,
/// 300 Stars, 20 Historical Boss Scrolls, 10 Exclusive Architectural Frames).
class ConquestChaptersCatalog {
  ConquestChaptersCatalog._();

  static const int maxChapterId = 10;

  static final List<ConquestChapter> chapters = List<ConquestChapter>.unmodifiable([
    ...buildConquestChapters1To4(),
    ...buildConquestChapters5To7(),
    ...buildConquestChapters8To10(),
  ]);

  static int get maxTotalStars => chapters.length * 30;

  static int get totalScrollsCount {
    var count = 0;
    for (final ch in chapters) {
      for (final s in ch.stages) {
        if (s.bossScrollId != null && s.bossScrollTitle != null) {
          count++;
        }
      }
    }
    return count;
  }

  static ConquestChapter chapterById(int chapterId) {
    return chapters.firstWhere(
      (c) => c.id == chapterId,
      orElse: () => chapters.first,
    );
  }

  static ConquestStage? stageById(int chapterId, int stageNumber) {
    final ch = chapterById(chapterId);
    for (final s in ch.stages) {
      if (s.stageNumber == stageNumber) return s;
    }
    return null;
  }
}
