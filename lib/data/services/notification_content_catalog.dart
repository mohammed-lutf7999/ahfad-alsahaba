import 'package:timezone/timezone.dart' as tz;

import '../../core/app_routes.dart';
import '../models/quote_model.dart';

/// Immutable notification copy payload used for status-bar scheduling.
class NotificationCopy {
  final String title;
  final String body;
  final String summaryText;
  final String payload;

  const NotificationCopy({
    required this.title,
    required this.body,
    required this.summaryText,
    required this.payload,
  });
}

/// Curated authentic Azkar, rotating Salaf quotes, and polite Comeback
/// reminder catalog for Android/iOS top-bar notifications.
class NotificationContentCatalog {
  NotificationContentCatalog._();

  static const List<NotificationCopy> morningAzkarPool = [
    NotificationCopy(
      title: '☀️ أذكار الصباح • أصبحنا وأصبح الملك لله',
      body:
          '«أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ» — افتح أذكار الصباح الآن.',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • بِك أصبحنا وبِك أمسينا',
      body:
          '«اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ وَإِلَيْكَ النُّشُورُ» — ابدأ صباحك بالطمأنينة والذكر.',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • سيّد الاستغفار',
      body:
          '«اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ» — حصّن يومك بأذكار الصباح في مكتبة الأحفاد.',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • رضيت بالله رباً',
      body:
          '«رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا» — اقرأ وردك الصباحي الآن.',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • بسم الله الذي لا يضر مع اسمه شيء',
      body:
          '«بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ» (ثلاثاً).',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • يا حي يا قيوم برحمتك أستغيث',
      body:
          '«يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ».',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '☀️ أذكار الصباح • علم نافع ورزق طيب',
      body:
          '«اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا» — صباح مبارك مع معركة أحفاد الصحابة.',
      summaryText: 'أذكار الصباح',
      payload: AppRoutes.library,
    ),
  ];

  static const List<NotificationCopy> eveningAzkarPool = [
    NotificationCopy(
      title: '🌙 أذكار المساء • أمسينا وأمسى الملك لله',
      body:
          '«أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ» — تصفّح أذكار المساء الآن.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • طمأنينة القلب',
      body:
          '«سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ» — اختم نهارك بذكر الله وحصن المسلم في المكتبة.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • اللهم بك أمسينا',
      body:
          '«اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ وَإِلَيْكَ الْمَصِيرُ» — ورد المساء بانتظارك.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • حسبي الله لا إله إلا هو',
      body:
          '«حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ» (سبعاً) — حافظ على وردك المسائي.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • العافية في الدنيا والآخرة',
      body:
          '«اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ» — اقرأ أذكار المساء كاملة في المكتبة.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • أعوذ بكلمات الله التامات',
      body:
          '«أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ» (ثلاثاً) — حفظك الله بحفظه في مسائك.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
    NotificationCopy(
      title: '🌙 أذكار المساء • الصلاة على النبي ﷺ',
      body:
          '«اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ» — من صلى عليَّ حين يمسي عشراً أدركته شفاعتي يوم القيامة.',
      summaryText: 'أذكار المساء',
      payload: AppRoutes.library,
    ),
  ];

  static const List<Quote> fallbackSalafQuotes = [
    Quote(
      id: 'fb_1',
      title: 'قيمة الوقت',
      author: 'ابن القيم الجوزية',
      text:
          'إضاعة الوقت أشد من الموت، لأن إضاعة الوقت تقطعك عن الله والدار الآخرة، والموت يقطعك عن الدنيا وأهلها.',
      reference: 'الفوائد لابن القيم',
    ),
    Quote(
      id: 'fb_2',
      title: 'التواضع والعلم',
      author: 'عمر بن الخطاب رضي الله عنه',
      text:
          'تعلموا العلم وعلموه الناس، وتعلموا الوقار والسكينة، وتواضعوا لمن تعلمتم منه ولمن علمتموه.',
      reference: 'جامع بيان العلم وفضله',
    ),
    Quote(
      id: 'fb_3',
      title: 'الذكر والأنس بالله',
      author: 'ابن القيم الجوزية',
      text:
          'في القلب خلة لا يسدها إلا ذكر الله تعالى، وفيه وحشة لا يزيلها إلا الأنس به.',
      reference: 'الوابل الصيب',
    ),
    Quote(
      id: 'fb_4',
      title: 'الاستقامة',
      author: 'أبو بكر الصديق رضي الله عنه',
      text:
          'لا خير في قول بلا عمل، ولا في عمل بلا نية، ولا في نية بلا إصابة سنة.',
      reference: 'شعب الإيمان',
    ),
    Quote(
      id: 'fb_5',
      title: 'حسن الظن بالله',
      author: 'الإمام أحمد بن حنبل',
      text: 'ثق بالله ثقة من لم ير إلا إحسانه.',
      reference: 'مناقب الإمام أحمد',
    ),
    Quote(
      id: 'fb_6',
      title: 'فضل العلم والحكمة',
      author: 'علي بن أبي طالب رضي الله عنه',
      text:
          'العلم نهر، والحكمة بحر، والعلماء حول النهر يطوفون، والحكماء وسط البحر يغوصون.',
      reference: 'فضائل الصحابة',
    ),
  ];

  static int dayIndex(DateTime date) {
    final startOfYear = DateTime(date.year, 1, 1);
    return date.difference(startOfYear).inDays.abs();
  }

  static NotificationCopy morningZikrFor(DateTime date) {
    final idx = dayIndex(date) % morningAzkarPool.length;
    return morningAzkarPool[idx];
  }

  static NotificationCopy eveningZikrFor(DateTime date) {
    final idx = dayIndex(date) % eveningAzkarPool.length;
    return eveningAzkarPool[idx];
  }

  static NotificationCopy salafQuoteFor(
    DateTime date, {
    List<Quote> loadedQuotes = const [],
    int offset = 0,
  }) {
    final pool = loadedQuotes.isNotEmpty ? loadedQuotes : fallbackSalafQuotes;
    final idx = (dayIndex(date) + offset) % pool.length;
    final quote = pool[idx];
    final author = quote.author.trim();
    final title = author.isNotEmpty
        ? '📜 قَبَس من السلف • $author'
        : '📜 قَبَس من أقوال السلف الصالح';
    final cleanText = quote.text.trim();
    return NotificationCopy(
      title: title,
      body: '«$cleanText» — افتح التطبيق لتأمّل المزيد من الحكم والتحديات.',
      summaryText: 'مقولات السلف',
      payload: AppRoutes.home,
    );
  }

  static NotificationCopy comeback24hCopy(
    DateTime date, {
    List<Quote> loadedQuotes = const [],
  }) {
    final pool = loadedQuotes.isNotEmpty ? loadedQuotes : fallbackSalafQuotes;
    final quote = pool[(dayIndex(date) + 3) % pool.length];
    return NotificationCopy(
      title: '📜 قَبَس اليوم وتحدّي الفرسان بانتظارك!',
      body:
          '«${quote.text.trim()}» (${quote.author.trim()}) — عُد الآن لمواصلة تقدمك وجولة اليوم!',
      summaryText: 'تذكير العودة',
      payload: AppRoutes.home,
    );
  }

  static const NotificationCopy comeback72hCopy = NotificationCopy(
    title: '⚔️ اشتقنا لك يا فارس! رايات الفتوحات تنتظرك',
    body:
        'أطلس الفتوحات الإسلامية وواحة الألغاز والمعرفة بانتظار عودتك — افتح التطبيق وأكمل مسيرتك الآن!',
    summaryText: 'تذكير العودة',
    payload: AppRoutes.conquestMap,
  );

  static const NotificationCopy comeback7dCopy = NotificationCopy(
    title: '👑 مهام الأسبوع الذهبية وألغاز جديدة بانتظارك!',
    body:
        'مضى أسبوع على آخر جولة — عُد الآن إلى «معركة أحفاد الصحابة» واستعدّ لتحدّي الأذكياء وجوائز الدنانير!',
    summaryText: 'تذكير العودة',
    payload: AppRoutes.puzzleOasis,
  );

  /// Ensures comeback / inactivity reminders NEVER wake the player during
  /// quiet night hours (22:00..07:59 local time). Shifts quiet-hour targets
  /// gently to 09:30 AM local time.
  static tz.TZDateTime clampToPoliteDaytime(tz.TZDateTime target) {
    if (target.hour >= 22) {
      final nextDay = target.add(const Duration(days: 1));
      return tz.TZDateTime(
        target.location,
        nextDay.year,
        nextDay.month,
        nextDay.day,
        9,
        30,
      );
    }
    if (target.hour < 8) {
      return tz.TZDateTime(
        target.location,
        target.year,
        target.month,
        target.day,
        9,
        30,
      );
    }
    return target;
  }
}
