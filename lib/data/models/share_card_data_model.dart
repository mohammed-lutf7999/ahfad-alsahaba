import 'package:flutter/material.dart';

import 'quote_model.dart';

/// Categories of viral share cards generated across gameplay and knowledge screens.
enum ShareCardKind {
  soloQuiz,
  conquestVictory,
  onlineMatchWin,
  rankUp,
  dailyQuote,
  libraryArticle;

  String get wireKey => name;

  String get arabicBadge {
    switch (this) {
      case ShareCardKind.soloQuiz:
        return 'إنجاز المسابقة';
      case ShareCardKind.conquestVictory:
        return 'نصر الفتوحات';
      case ShareCardKind.onlineMatchWin:
        return 'بطل النزال المباشر';
      case ShareCardKind.rankUp:
        return 'ترقية ملكية';
      case ShareCardKind.dailyQuote:
        return 'قَبَسٌ من نور السلف';
      case ShareCardKind.libraryArticle:
        return 'مخطوطة من المكتبة';
    }
  }

  IconData get badgeIcon {
    switch (this) {
      case ShareCardKind.soloQuiz:
        return Icons.emoji_events_rounded;
      case ShareCardKind.conquestVictory:
        return Icons.military_tech_rounded;
      case ShareCardKind.onlineMatchWin:
        return Icons.sports_kabaddi_rounded;
      case ShareCardKind.rankUp:
        return Icons.workspace_premium_rounded;
      case ShareCardKind.dailyQuote:
        return Icons.auto_awesome_rounded;
      case ShareCardKind.libraryArticle:
        return Icons.auto_stories_rounded;
    }
  }
}

/// Immutable payload powering `ViralShareCardRenderBox` and `ShareActionBottomSheet`.
class ShareCardData {
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ahfad.alsahaba.battle';

  final ShareCardKind kind;
  final String headline;
  final String subtitle;
  final String highlightText;
  final String secondaryMeta;
  final String playerName;
  final String playerRank;
  final int? stars;
  final Color accentColor;
  final String shareCaption;

  const ShareCardData({
    required this.kind,
    required this.headline,
    required this.subtitle,
    required this.highlightText,
    this.secondaryMeta = '',
    this.playerName = '',
    this.playerRank = '',
    this.stars,
    this.accentColor = const Color(0xFFF3C644),
    required this.shareCaption,
  });

  factory ShareCardData.soloQuiz({
    required String categoryName,
    required int levelNumber,
    required int correctAnswers,
    required int totalQuestions,
    required int totalScore,
    required int stars,
    required String playerName,
    required String playerRank,
  }) {
    final pct = totalQuestions > 0
        ? ((correctAnswers / totalQuestions) * 100).round()
        : 0;
    return ShareCardData(
      kind: ShareCardKind.soloQuiz,
      headline: '$categoryName • المستوى $levelNumber',
      subtitle: 'أجبتُ على $correctAnswers من $totalQuestions أسئلة بدقة $pct%',
      highlightText: '+$totalScore نقطة مجد',
      secondaryMeta: 'هل تستطيع تحطيم رقمي؟',
      playerName: playerName,
      playerRank: playerRank,
      stars: stars.clamp(0, 3),
      accentColor: const Color(0xFFF3C644),
      shareCaption:
          '🏆 أتممتُ المستوى $levelNumber في «$categoryName» بنتيجة $totalScore نقطة ($stars/3 نجوم) داخل «معركة أحفاد الصحابة»!\n'
          'حمّل التطبيق وتحدّني الآن ⚔️:\n$playStoreUrl',
    );
  }

  factory ShareCardData.conquestVictory({
    required String stageTitle,
    required bool isBoss,
    required int stars,
    required int correctCount,
    required int totalQuestions,
    required int coinsAwarded,
    required String playerName,
    required String playerRank,
    String? unlockedTitle,
  }) {
    return ShareCardData(
      kind: ShareCardKind.conquestVictory,
      headline: stageTitle,
      subtitle: isBoss
          ? 'نصرٌ تاريخيٌّ مبين على حصن الزعيم!'
          : 'فُتحت المرحلة بنجاح ($correctCount / $totalQuestions)',
      highlightText: unlockedTitle != null && unlockedTitle.isNotEmpty
          ? 'لقب جديد: $unlockedTitle'
          : (coinsAwarded > 0
              ? '+$coinsAwarded دينار ذهبي من الفتح'
              : 'إتمام بطولي بـ $stars نجوم'),
      secondaryMeta: 'خريطة الفتوحات الإسلامية 2.5D',
      playerName: playerName,
      playerRank: playerRank,
      stars: stars.clamp(1, 3),
      accentColor: const Color(0xFF10B981),
      shareCaption:
          '⚔️ حققتُ نصراً تاريخياً في «$stageTitle» ($stars/3 نجوم) على خريطة الفتوحات في «معركة أحفاد الصحابة»!\n'
          'هل تستطيع فتح المراحل القادمة؟ 🗺️:\n$playStoreUrl',
    );
  }

  factory ShareCardData.onlineMatchWin({
    required int myScore,
    required int opponentScore,
    required String opponentName,
    required int trophyDelta,
    required String playerName,
    required String playerRank,
  }) {
    final deltaLabel = trophyDelta > 0 ? '+$trophyDelta كأساً' : 'نصر شريف';
    return ShareCardData(
      kind: ShareCardKind.onlineMatchWin,
      headline: 'انتصارٌ في النزال المباشر!',
      subtitle: 'تفوّقتُ على «$opponentName» بنتيجة $myScore مقابل $opponentScore',
      highlightText: deltaLabel,
      secondaryMeta: 'ميادين التحدي التنافسية',
      playerName: playerName,
      playerRank: playerRank,
      accentColor: const Color(0xFF38BDF8),
      shareCaption:
          '⚔️ فزتُ في نزال مباشر بنتيجة ($myScore – $opponentScore) في «معركة أحفاد الصحابة»!\n'
          'ادخل الميدان وتحدّني الآن 👑:\n$playStoreUrl',
    );
  }

  factory ShareCardData.rankUp({
    required int newLevel,
    required String newTitle,
    required int coinsAwarded,
    required String playerName,
    required Color badgeColor,
  }) {
    return ShareCardData(
      kind: ShareCardKind.rankUp,
      headline: 'المستوى $newLevel • $newTitle',
      subtitle: 'ارتقاءٌ جديد في سُلّم فرسان المعرفة',
      highlightText: coinsAwarded > 0
          ? 'مكافأة الترقية: +$coinsAwarded دينار'
          : 'رتبة ملكية جديدة',
      secondaryMeta: 'مسار المجد الـ 100',
      playerName: playerName,
      playerRank: newTitle,
      accentColor: badgeColor,
      shareCaption:
          '👑 بحمد الله ارتقيتُ إلى المستوى $newLevel ونلتُ لقب «$newTitle» في «معركة أحفاد الصحابة»!\n'
          'حمّل التطبيق ونافسني الآن ⚔️:\n$playStoreUrl',
    );
  }

  factory ShareCardData.dailyQuote(Quote quote) {
    final cleanRef = quote.reference.trim();
    return ShareCardData(
      kind: ShareCardKind.dailyQuote,
      headline: quote.title.trim().isNotEmpty ? quote.title : 'حكمة اليوم',
      subtitle: '« ${quote.text.trim()} »',
      highlightText: '— ${quote.author.trim()}',
      secondaryMeta: cleanRef,
      accentColor: const Color(0xFFF3C644),
      shareCaption:
          '✨ « ${quote.text.trim()} »\n— ${quote.author.trim()}${cleanRef.isNotEmpty ? ' ($cleanRef)' : ''}\n\n'
          'عبر تطبيق «معركة أحفاد الصحابة» 📖:\n$playStoreUrl',
    );
  }

  factory ShareCardData.libraryArticle({
    required String sectionTitle,
    required String title,
    required String content,
    String subtitle = '',
    String sourceRef = '',
  }) {
    final trimmed = content.trim();
    final excerpt = trimmed.length > 260
        ? '${trimmed.substring(0, 257).trim()}…'
        : trimmed;
    final cleanSource = sourceRef.trim();
    return ShareCardData(
      kind: ShareCardKind.libraryArticle,
      headline: title.trim(),
      subtitle: excerpt,
      highlightText: subtitle.trim().isNotEmpty ? subtitle.trim() : sectionTitle,
      secondaryMeta: cleanSource.isNotEmpty ? 'المصدر: $cleanSource' : sectionTitle,
      accentColor: const Color(0xFF38BDF8),
      shareCaption:
          '📖 $title\n\n$trimmed${cleanSource.isNotEmpty ? '\n\n📚 المصدر: $cleanSource' : ''}\n\n'
          'من «مكتبة الأحفاد» في تطبيق معركة أحفاد الصحابة:\n$playStoreUrl',
    );
  }
}
