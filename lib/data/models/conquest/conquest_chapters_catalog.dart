import 'package:flutter/material.dart';
import 'conquest_models.dart';

/// Canonical catalog of all 4 historical Conquest Campaign Chapters (40 Stages).
///
/// Coordinates `(x, y)` are normalized (`0..1`) along the measured S-Curve sandy
/// caravan road of the 9:16 portrait chapter canvas (Stage 1 bottom → Stage 10 top).
class ConquestChaptersCatalog {
  ConquestChaptersCatalog._();

  static const String _ch1HijazBiome =
      'assets/images/conquest/ch1_hijaz_biome.webp';
  static const String _ch2LevantBiome =
      'assets/images/conquest/ch2_levant_iraq_biome.webp';
  static const String _ch3EgyptMaghrebBiome =
      'assets/images/conquest/ch3_egypt_maghreb_biome.webp';
  static const String _ch4AndalusBiome =
      'assets/images/conquest/ch4_andalus_biome.webp';

  static const List<Offset> _ch1Coords = [
    Offset(0.35, 0.905), // Stage 1
    Offset(0.49, 0.825), // Stage 2
    Offset(0.58, 0.745), // Stage 3
    Offset(0.48, 0.665), // Stage 4 (Chest 250)
    Offset(0.43, 0.585), // Stage 5 (Boss 5)
    Offset(0.57, 0.505), // Stage 6
    Offset(0.53, 0.430), // Stage 7 (Chest 350)
    Offset(0.39, 0.355), // Stage 8
    Offset(0.57, 0.280), // Stage 9
    Offset(0.49, 0.195), // Stage 10 (Boss 10 + Chest 500)
  ];

  static const List<Offset> _ch2Coords = [
    Offset(0.33, 0.905), // Stage 1
    Offset(0.44, 0.825), // Stage 2
    Offset(0.56, 0.745), // Stage 3
    Offset(0.50, 0.665), // Stage 4 (Chest 250)
    Offset(0.44, 0.585), // Stage 5 (Boss Yarmouk)
    Offset(0.57, 0.505), // Stage 6
    Offset(0.50, 0.430), // Stage 7 (Chest Qadisiyah)
    Offset(0.41, 0.355), // Stage 8
    Offset(0.59, 0.280), // Stage 9
    Offset(0.50, 0.195), // Stage 10 (Boss Jerusalem + Chest 500)
  ];

  static const List<Offset> _ch3Coords = [
    Offset(0.33, 0.905), // Stage 1
    Offset(0.43, 0.825), // Stage 2
    Offset(0.55, 0.745), // Stage 3
    Offset(0.49, 0.665), // Stage 4 (Chest Fustat)
    Offset(0.44, 0.585), // Stage 5 (Boss Alexandria)
    Offset(0.58, 0.505), // Stage 6
    Offset(0.45, 0.430), // Stage 7 (Chest Dhat al-Sawari)
    Offset(0.48, 0.355), // Stage 8 (Kairouan)
    Offset(0.60, 0.280), // Stage 9
    Offset(0.49, 0.195), // Stage 10 (Boss Tangier + Chest 500)
  ];

  static const List<Offset> _ch4Coords = [
    Offset(0.47, 0.905), // Stage 1 (Tarif)
    Offset(0.49, 0.825), // Stage 2 (Gibraltar)
    Offset(0.59, 0.745), // Stage 3 (Guadalete)
    Offset(0.46, 0.665), // Stage 4 (Chest Cordoba)
    Offset(0.43, 0.585), // Stage 5 (Boss Musa)
    Offset(0.58, 0.505), // Stage 6 (Bridge of Cordoba)
    Offset(0.48, 0.430), // Stage 7 (Chest Abd al-Rahman)
    Offset(0.42, 0.355), // Stage 8 (Libraries)
    Offset(0.60, 0.280), // Stage 9 (Scholars)
    Offset(0.50, 0.195), // Stage 10 (Boss Alhambra/Andalus + Chest 500)
  ];

  static final List<ConquestChapter> chapters = [
    _buildChapter1Hijaz(),
    _buildChapter2LevantAndIraq(),
    _buildChapter3EgyptAndMaghreb(),
    _buildChapter4Andalus(),
  ];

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

  static ConquestStage _stage({
    required int ch,
    required int num,
    required String title,
    required String hijriDate,
    required String microLore,
    required String fullStory,
    bool isLandmark = false,
    String? bossTitleId,
    String? bossTitleName,
    String? bossScrollId,
    String? bossScrollTitle,
  }) {
    final coords = switch (ch) {
      2 => _ch2Coords,
      3 => _ch3Coords,
      4 => _ch4Coords,
      _ => _ch1Coords,
    };
    final pos = coords[(num - 1).clamp(0, coords.length - 1)];
    final chestCoins = num == 4
        ? 250
        : num == 7
            ? 350
            : num == 10
                ? 500
                : 0;
    return ConquestStage(
      chapterId: ch,
      stageNumber: num,
      title: title,
      hijriDate: hijriDate,
      microLore: microLore,
      fullStory: fullStory,
      x: pos.dx,
      y: pos.dy,
      isBoss: num == 5 || num == 10,
      isLandmark: isLandmark,
      chestCoins: chestCoins,
      bossTitleId: bossTitleId,
      bossTitleName: bossTitleName,
      bossScrollId: bossScrollId,
      bossScrollTitle: bossScrollTitle,
    );
  }

  static ConquestChapter _buildChapter1Hijaz() {
    return ConquestChapter(
      id: 1,
      categoryId: 'campaign_ch1',
      title: 'فجر الرسالة وبناء الدولة في الحجاز',
      subtitle: 'من غار حراء ودار الأرقم إلى بدر والفتح الأعظم لمكة',
      hijriSpan: '13 ق.هـ — 8 هـ',
      biomeAssetPath: _ch1HijazBiome,
      chapterFrameId: 'frame_conquest_ch1',
      chapterFrameName: 'إطار راية الحجاز الذهبي',
      stages: [
        _stage(
          ch: 1,
          num: 1,
          title: 'فجر البعثة ودار الأرقم',
          hijriDate: '1–10 بعثة',
          microLore:
              'من غار حراء أشرق نور الوحي، وفي دار الأرقم تربّى الرعيل الأول على الإيمان والصبر.',
          fullStory:
              'بدأت الدعوة الإسلامية في مكة المكرمة بنزول جبريل عليه السلام بآيات سورة العلق في غار حراء. واجتمع السابقون الأولون في دار الأرقم بن أبي الأرقم عند الصفا يتلون القرآن ويبنون صرح العقيدة في صمت وحكمة قبل الجهر بالدعوة.',
        ),
        _stage(
          ch: 1,
          num: 2,
          title: 'بيعة العقبة وبشائر يثرب',
          hijriDate: '12–13 بعثة',
          microLore:
              'بايع الأنصار النبي ﷺ على النصرة، ومضى مصعب بن عمير أول سفير يفتح قلوب يثرب بالقرآن.',
          fullStory:
              'التقى النبي ﷺ بوفد من أهل يثرب عند العقبة في موسم الحج، ثم أرسل معهم مصعب بن عمير معلماً، فأسلم سادات الأوس والخزرج كسعد بن معاذ وأسيد بن حضير، وتوّج ذلك ببيعة العقبة الكبرى التي مهّدت لقيام دولة الإسلام.',
        ),
        _stage(
          ch: 1,
          num: 3,
          title: 'الهجرة المباركة وغار ثور',
          hijriDate: '1 هـ',
          microLore:
              'في صحبة الصديق وتوكلٍ لا يتزعزع، انطلقت أعظم رحلة غيّرت مجرى التاريخ البشري.',
          fullStory:
              'بات علي بن أبي طالب في فراش النبي ﷺ ليرد الأمانات، ومكث النبي ﷺ وأبو بكر ثلاث ليالٍ في غار ثور برعاية أسماء ذات النطاقين وعبد الله بن أريقط حتى وصلا قباء فأسسا أول مسجد على التقوى.',
        ),
        _stage(
          ch: 1,
          num: 4,
          title: 'بناء المسجد النبوي والمؤاخاة',
          hijriDate: '1–2 هـ',
          microLore:
              'آخى النبي ﷺ بين المهاجرين والأنصار وكتب صحيفة المدينة أول دستور للعدل والتكافل.',
          fullStory:
              'اشترى النبي ﷺ مربد الغلامين سهل وسهيل لبناء المسجد النبوي ليكون مركز العبادة والشورى والقضاء، وآخى بين المهاجرين والأنصار، ورفع بلال أول أذان في الإسلام، ووُضعت صحيفة المدينة لتنظيم الدولة الناشئة.',
          isLandmark: true,
        ),
        _stage(
          ch: 1,
          num: 5,
          title: 'غزوة بدر الكبرى',
          hijriDate: '17 رمضان 2 هـ',
          microLore:
              'يوم الفرقان الذي التقى فيه ثلاثمائة وثلاثة عشر مؤمناً بجيش قريش فأيدهم الله بنصره.',
          fullStory:
              'استشار النبي ﷺ أصحابه فنزلوا عند أدنى ماء بدر برأي الحباب بن المنذر، ورفع العريش بمشورة سعد بن معاذ، وتنزلت الملائكة تثبّت المؤمنين حتى كُسرت شوكة قريش، وجعل النبي ﷺ فداء الأسرى المتعلمين تعليم أبناء المدينة القراءة والكتابة.',
          bossTitleId: 'title_conquest_ch1_b5',
          bossTitleName: 'فارس يوم الفرقان',
          bossScrollId: 'scroll_conquest_ch1_b5',
          bossScrollTitle: 'مخطوطة بدر ويوم الفرقان',
        ),
        _stage(
          ch: 1,
          num: 6,
          title: 'غزوة أحد ودروس الثبات',
          hijriDate: 'شوال 3 هـ',
          microLore:
              'عند جبل أحد تجلّت بطولات حمزة وأم عمارة، وسُطّر أعظم درس في طاعة القائد والانضباط.',
          fullStory:
              'خرجت قريش بثلاثة آلاف مقاتل، فأمّر النبي ﷺ عبد الله بن جبير على خمسين رامياً فوق جبل الرماة. ولما خالف بعضهم الأمر انقلبت الكفة فثبت النبي ﷺ ومعه طلحة وأم عمارة، واستشهد سيد الشهداء حمزة بن عبد المطلب رضي الله عنه.',
        ),
        _stage(
          ch: 1,
          num: 7,
          title: 'غزوة الأحزاب وحفر الخندق',
          hijriDate: 'شوال 5 هـ',
          microLore:
              'أشار سلمان بحفر الخندق، وحاصرت عشرة آلاف مقاتل المدينة فردّ الله كيدهم بالريح والثبات.',
          fullStory:
              'اجتمعت قريش وغطفان وحلفاؤهم لحصار المدينة، فأشار سلمان الفارسي بخطة الخندق شمالاً، وشارك النبي ﷺ بيديه في الحفر. وبحنكة نعيم بن مسعود ثم الريح العاتية تفكك حلف الأحزاب وبدأ عصر المبادرة الإسلامية.',
          isLandmark: true,
        ),
        _stage(
          ch: 1,
          num: 8,
          title: 'صلح الحديبية وبيعة الرضوان',
          hijriDate: 'ذو القعدة 6 هـ',
          microLore:
              'بايع الصحابة تحت الشجرة، وكتب النبي ﷺ هدنة عشر سنوات سماها الله فتحاً مبيناً.',
          fullStory:
              'خرج النبي ﷺ معتمراً في ألف وأربعمائة صحابي، فبايعوه بيعة الرضوان تحت الشجرة، ثم وقّع صلح الحديبية الذي فتح أبواب الدعوة في الجزيرة العربية ومهّد لإسلام خالد بن الوليد وعمرو بن العاص.',
        ),
        _stage(
          ch: 1,
          num: 9,
          title: 'غزوة خيبر ورسائل الملوك',
          hijriDate: '7–8 هـ',
          microLore:
              'فتح عليّ حصون خيبر، ومضت رسائل النبي ﷺ إلى هرقل وكسرى والمقوقس تعلن عالمية الرسالة.',
          fullStory:
              'أعطى النبي ﷺ الراية لعلي بن أبي طالب ففتح الله حصون خيبر، وعاد جعفر بن أبي طالب من الحبشة، ووجه النبي ﷺ سفراءه إلى ملوك الأرض، ثم سطّر القادة الثلاثة وخالد بن الوليد ملحمة مؤتة على تخوم الشام.',
        ),
        _stage(
          ch: 1,
          num: 10,
          title: 'الفتح الأعظم لمكة المكرمة',
          hijriDate: '20 رمضان 8 هـ',
          microLore:
              'دخل النبي ﷺ مكة مطأطئ الرأس تواضعاً في عشرة آلاف صحابي، وأعلن العفو الخالد: اذهبوا فأنتم الطلقاء.',
          fullStory:
              'بعد نقض قريش عهد الحديبية، زحف النبي ﷺ بعشرة آلاف صحابي بنظام مذهل ففتح مكة سلماً، وطهّر الكعبة من الأصنام وهو يتلو «جاء الحق وزهق الباطل»، وردّ مفتاحها لبني شيبة، وصدح بلال بالأذان من فوق الكعبة.',
          isLandmark: true,
          bossTitleId: 'title_conquest_ch1_b10',
          bossTitleName: 'حامل راية الفتح الأعظم',
          bossScrollId: 'scroll_conquest_ch1_b10',
          bossScrollTitle: 'مخطوطة الفتح الأعظم والعفو النبوي',
        ),
      ],
    );
  }

  static ConquestChapter _buildChapter2LevantAndIraq() {
    return ConquestChapter(
      id: 2,
      categoryId: 'campaign_ch2',
      title: 'فتوحات الشام والعراق وبيت المقدس',
      subtitle: 'عبقرية اليرموك والقادسية والعهدة العمرية في القدس',
      hijriSpan: '12 هـ — 16 هـ',
      biomeAssetPath: _ch2LevantBiome,
      chapterFrameId: 'frame_conquest_ch2',
      chapterFrameName: 'إطار زيتون الشام والقدس',
      stages: [
        _stage(
          ch: 2,
          num: 1,
          title: 'انطلاق الجيوش في عهد الصديق',
          hijriDate: '12 هـ',
          microLore:
              'أنفذ أبو بكر الصديق جيش أسامة وأوصى القادة بأخلاق الحرب الإسلامية العادلة.',
          fullStory:
              'بعد توحيد الجزيرة العربية، أرسل أبو بكر الصديق رضي الله عنه أربعة جيوش نحو الشام ووجّه خالد بن الوليد والمثنى بن حارثة نحو تخوم العراق مع الوصايا العشر الخالدة في الرحمة وحفظ الأرواح والعمران.',
        ),
        _stage(
          ch: 2,
          num: 2,
          title: 'ذات السلاسل وفتح الحيرة',
          hijriDate: '12 هـ',
          microLore:
              'انتصر خالد بن الوليد على جيش هرمز وفتح الحيرة بصلح كريم يحفظ حرية أهلها.',
          fullStory:
              'خاض خالد بن الوليد معركة ذات السلاسل ثم فتح الأنبار وعين التمر والحيرة في العراق، مبرماً عهداً نموذجياً يضمن لأهلها الأمان وحرية العبادة والعدل.',
        ),
        _stage(
          ch: 2,
          num: 3,
          title: 'مسير خالد عبر صحراء السماوة',
          hijriDate: '13 هـ',
          microLore:
              'عبر سيف الله الصحراء المقفرة في خمسة أيام لنجدة إخوانه في الشام بعبقرية فذة.',
          fullStory:
              'استجاب خالد بن الوليد لأمر الصديق بالتوجه من العراق إلى الشام، فسلك طريقاً صحراوياً مختصراً فاجأ به الروم عند بصرى وأعاد التوازن لجيوش المسلمين.',
        ),
        _stage(
          ch: 2,
          num: 4,
          title: 'أجنادين وفتح دمشق',
          hijriDate: '13–14 هـ',
          microLore:
              'توحّدت الرايات في أجنادين، ثم فُتحت دمشق العريقة بتكامل أبي عبيدة وخالد.',
          fullStory:
              'حقق المسلمون نصراً حاسماً في أجنادين، ثم حاصروا دمشق حتى فُتحت صلحاً على يد أمين الأمة أبي عبيدة بن الجراح رضي الله عنه وعمّ الأمان أرجاءها.',
          isLandmark: true,
        ),
        _stage(
          ch: 2,
          num: 5,
          title: 'معركة اليرموك الفاصلة',
          hijriDate: '15 هـ',
          microLore:
              'قاد خالد بن الوليد كراديس الجيش الستة والثلاثين فكانت أكبر ملحمة فتحت أبواب الشام.',
          fullStory:
              'في رجب سنة 15 هـ التقى نحو أربعين ألف مسلم بجحافل الروم عند نهر اليرموك. ونظم خالد الجيش بنظام الكراديس وثبت عكرمة بن أبي جهل وأبو عبيدة حتى انكسر جيش الروم ودخلت الشام عهد الإسلام.',
          bossTitleId: 'title_conquest_ch2_b5',
          bossTitleName: 'بطل كراديس اليرموك',
          bossScrollId: 'scroll_conquest_ch2_b5',
          bossScrollTitle: 'مخطوطة عبقرية اليرموك',
        ),
        _stage(
          ch: 2,
          num: 6,
          title: 'تعبئة الفاروق لجبهة العراق',
          hijriDate: '14–15 هـ',
          microLore:
              'ولّى عمر بن الخطاب سعد بن أبي وقاص قيادة جيوش العراق وأمده بالقعقاع والصحابة.',
          fullStory:
              'بعد يوم الجسر ومعركة البويب التي قادها المثنى بن حارثة، استنفر عمر بن الخطاب أهل الشجاعة والخبرة واختار خال النبي ﷺ سعد بن أبي وقاص قائداً عاماً لمواجهة الإمبراطورية الفارسية.',
        ),
        _stage(
          ch: 2,
          num: 7,
          title: 'ملحمة القادسية (أيامها الأربعة)',
          hijriDate: 'شعبان 15 هـ',
          microLore:
              'في أرماث وأغواث وعماس وليلة الهرير، سطّر سعد والقعقاع والخنساء أعظم ملاحم التاريخ.',
          fullStory:
              'في سنة 15 هـ دارت معركة القادسية أربعة أيام متواصلة أمام جيش رستم والفيلة. أدار سعد المعركة بحكمة، ووصل القعقاع بن عمرو بمدد الشام، وحسم المسلمون النصر المبين بعد مقتل رستم.',
          isLandmark: true,
        ),
        _stage(
          ch: 2,
          num: 8,
          title: 'عبور دجلة وفتح المدائن',
          hijriDate: 'صفر 16 هـ',
          microLore:
              'اقتحم الفرسان نهر دجلة متوكلين على الله، وتحققت بشارة النبي ﷺ بسواري كسرى.',
          fullStory:
              'بعد القادسية سار سعد بن أبي وقاص إلى المدائن عاصمة الساسانيين، فعبر المسلمون نهر دجلة، ودخلوا إيوان كسرى وهم يتلون ﴿كَمْ تَرَكُوا مِن جَنَّاتٍ وَعُيُونٍ﴾، وألبس عمر سراقة بن مالك سواري كسرى.',
        ),
        _stage(
          ch: 2,
          num: 9,
          title: 'حصار إيلياء ورحلة الفاروق',
          hijriDate: '16 هـ',
          microLore:
              'طلب أهل بيت المقدس تسليم المفاتيح لأمير المؤمنين عمر بنفسه، فسار إليهم متواضعاً مع غلامه.',
          fullStory:
              'حاصر أبو عبيدة وعمرو بن العاص بيت المقدس، فاشترط البطريق صفرونيوس أن يتسلمها عمر بن الخطاب شخصياً، فقدم من المدينة على راحلته يتناوبها مع غلامه في مشهد أذهل العالم عدلاً وتواضعاً.',
        ),
        _stage(
          ch: 2,
          num: 10,
          title: 'فتح بيت المقدس والعهدة العمرية',
          hijriDate: '16 هـ',
          microLore:
              'كتب عمر بن الخطاب العهدة العمرية ضماناً للأمان وحرية العبادة، وأقام الصلاة في رحاب الأقصى.',
          fullStory:
              'في سنة 16 هـ تسلم الفاروق مفاتيح بيت المقدس وكتب العهدة العمرية التاريخية التي كفلت لأهل إيلياء أمان أنفسهم وأموالهم وكنائسهم، ورفض الصلاة داخل كنيسة القيامة خشية أن تُتخذ مسجداً بعده.',
          isLandmark: true,
          bossTitleId: 'title_conquest_ch2_b10',
          bossTitleName: 'حارس العهدة العمرية',
          bossScrollId: 'scroll_conquest_ch2_b10',
          bossScrollTitle: 'مخطوطة العهدة العمرية وفتح القدس',
        ),
      ],
    );
  }

  static ConquestChapter _buildChapter3EgyptAndMaghreb() {
    return ConquestChapter(
      id: 3,
      categoryId: 'campaign_ch3',
      title: 'مصر والمغرب الإسلامي',
      subtitle: 'من الفسطاط والإسكندرية إلى القيروان وشواطئ الأطلسي',
      hijriSpan: '19 هـ — 89 هـ',
      biomeAssetPath: _ch3EgyptMaghrebBiome,
      chapterFrameId: 'frame_conquest_ch3',
      chapterFrameName: 'إطار منارة الفسطاط والقيروان',
      stages: [
        _stage(
          ch: 3,
          num: 1,
          title: 'مسير عمرو بن العاص إلى مصر',
          hijriDate: '19 هـ',
          microLore:
              'استأذن عمرو بن العاص الفاروق في فتح مصر لتأمين الشام وإخراج أهلها من ظلم الروم.',
          fullStory:
              'عبر عمرو بن العاص رضي الله عنه العريش والفرما وبلبيس في أربعة آلاف مقاتل، فاستقبله أهل مصر بالترحاب لما وجدوه من عدل المسلمين مقارنة بجور الحكم البيزنطي.',
        ),
        _stage(
          ch: 3,
          num: 2,
          title: 'مدد الزبير ومعركة عين شمس',
          hijriDate: '19 هـ',
          microLore:
              'أمدّ عمر الجيش بالزبير بن العوام والمقداد وعبادة بن الصامت، فانتصر المسلمون بعين شمس.',
          fullStory:
              'بعث الفاروق أربعة آلاف مقاتل على رأس كل ألف رجل بألف؛ منهم الزبير بن العوام وعبادة بن الصامت، وخاض المسلمون معركة عين شمس الحاسمة التي مهّدت لحصار حصن بابليون.',
        ),
        _stage(
          ch: 3,
          num: 3,
          title: 'فتح حصن بابليون',
          hijriDate: '20 هـ',
          microLore:
              'تسلّق الزبير بن العوام أسوار الحصن المنيع مكبّراً ففُتحت الأبواب صلحاً وأماناً.',
          fullStory:
              'بعد سبعة أشهر من الحصار، ارتقى الزبير بن العوام السور مع فرسان قلائل وكبّر فظن الروم اقتحام الجيش كله فطلبوا الصلح وتم فتح الحصن بعهد كريم.',
        ),
        _stage(
          ch: 3,
          num: 4,
          title: 'تأسيس الفسطاط وجامع عمرو',
          hijriDate: '21 هـ',
          microLore:
              'بُنيت الفسطاط وأول جامع في إفريقيا ليكون منارة علم وقضاء وعدالة على ضفاف النيل.',
          fullStory:
              'اختطّ عمرو بن العاص مدينة الفسطاط في موضع فسطاطه، وأنشأ جامع عمرو بن العاص أول مسجد في إفريقيا، وأعاد حفر خليج أمير المؤمنين لتجري الخيرات بين مصر والحجاز.',
          isLandmark: true,
        ),
        _stage(
          ch: 3,
          num: 5,
          title: 'فتح الإسكندرية وأمان مصر',
          hijriDate: '21 هـ',
          microLore:
              'سقطت أعظم حواضر البحر المتوسط في يد المسلمين دون هدم أو نهب، وعاد للأقباط حريتهم.',
          fullStory:
              'عقد عمرو بن العاص صلح الإسكندرية الذي أنهى الوجود البيزنطي في مصر، وأعاد البطريرك بنيامين بعد ثلاث عشرة سنة من الاختباء، فدخلت مصر عهداً جديداً من التسامح والعمران.',
          bossTitleId: 'title_conquest_ch3_b5',
          bossTitleName: 'باني الفسطاط وفاتح النيل',
          bossScrollId: 'scroll_conquest_ch3_b5',
          bossScrollTitle: 'مخطوطة فتح مصر وعدالة الفسطاط',
        ),
        _stage(
          ch: 3,
          num: 6,
          title: 'برقة وطرابلس وبدايات إفريقية',
          hijriDate: '22–27 هـ',
          microLore:
              'تقدم المسلمون غرباً بصلح برقة وطرابلس ثم معركة سبيطلة في عهد ذي النورين عثمان.',
          fullStory:
              'فتح عمرو بن العاص برقة وطرابلس، ثم قاد عبد الله بن سعد بن أبي السرح حملة إفريقية في عهد عثمان بن عفان بمشاركة العبادلة السبعة وانتصروا في سبيطلة.',
        ),
        _stage(
          ch: 3,
          num: 7,
          title: 'معركة ذات الصواري البحرية',
          hijriDate: '34 هـ',
          microLore:
              'أول نصر بحري إسلامي عظيم كسر هيمنة الأسطول البيزنطي على البحر الأبيض المتوسط.',
          fullStory:
              'أُنشئ الأسطول الإسلامي في عهد عثمان بن عفان، وخاض المسلمون معركة ذات الصواري أمام مئات السفن البيزنطية فربطوا السفن وقاتلوا بشجاعة فانتصروا نصراً غيّر موازين البحر المتوسط.',
          isLandmark: true,
        ),
        _stage(
          ch: 3,
          num: 8,
          title: 'عقبة بن نافع وتأسيس القيروان',
          hijriDate: '50 هـ',
          microLore:
              'خطّ عقبة بن نافع مدينة القيروان ومسجدها الجامع لتكون قلب العلم والفتوحات في المغرب.',
          fullStory:
              'أسس عقبة بن نافع رضي الله عنه مدينة القيروان في تونس سنة 50 هـ لتكون قاعدة آمنة للجيوش ومنارة علمية أشعت على شمال إفريقيا وأوروبا لقرون.',
        ),
        _stage(
          ch: 3,
          num: 9,
          title: 'توحيد المغرب وإسلام الأمازيغ',
          hijriDate: '62–85 هـ',
          microLore:
              'وصل عقبة إلى شواطئ الأطلسي، وأكمل حسان بن النعمان وموسى بن نصير توحيد المغرب بالعلم والعدل.',
          fullStory:
              'بلغ عقبة بن نافع المحيط الأطلسي داعياً إلى الله، ثم جاء حسان بن النعمان وموسى بن نصير فبعثوا الفقهاء يعلمون أهل المغرب القرآن حتى صار الأمازيغ حماة الإسلام وقادته.',
        ),
        _stage(
          ch: 3,
          num: 10,
          title: 'موسى بن نصير وطنجة نحو المضيق',
          hijriDate: '89 هـ',
          microLore:
              'استقرت راية الإسلام في طنجة وتهيأ طارق بن زياد للعبور التاريخي نحو الأندلس.',
          fullStory:
              'استقرت بلاد المغرب في أمن وازدهار تحت قيادة موسى بن نصير، وأصبح طارق بن زياد والياً على طنجة مهيئاً الصفحة التالية المشرقة في تاريخ الحضارة الإسلامية: فتح الأندلس.',
          isLandmark: true,
          bossTitleId: 'title_conquest_ch3_b10',
          bossTitleName: 'فارس القيروان والأطلسي',
          bossScrollId: 'scroll_conquest_ch3_b10',
          bossScrollTitle: 'مخطوطة عقبة والقيروان وتوحيد المغرب',
        ),
      ],
    );
  }

  static ConquestChapter _buildChapter4Andalus() {
    return ConquestChapter(
      id: 4,
      categoryId: 'campaign_ch4',
      title: 'الأندلس وقرطبة: منارة الحضارة',
      subtitle: 'من عبور طارق بن زياد إلى ازدهار قرطبة والعلوم الأندلسية',
      hijriSpan: '92 هـ — 350 هـ',
      biomeAssetPath: _ch4AndalusBiome,
      chapterFrameId: 'frame_conquest_ch4',
      chapterFrameName: 'إطار قصر قرطبة الأندلسي',
      stages: [
        _stage(
          ch: 4,
          num: 1,
          title: 'سرية طريف بن مالك الاستطلاعية',
          hijriDate: 'رمضان 91 هـ',
          microLore:
              'انطلقت أول بعثة استكشافية بأربعمائة فارس نحو جنوب شبه الجزيرة الإيبيرية بسلامة وإتقان.',
          fullStory:
              'أرسل موسى بن نصير سرية استطلاعية بقيادة طريف بن مالك نزلت في الجزيرة التي حملت اسمه (طريفة)، وعادت بمعلومات دقيقة مهّدت لخطة العبور الكبرى.',
        ),
        _stage(
          ch: 4,
          num: 2,
          title: 'عبور المضيق وجبل طارق',
          hijriDate: 'رجب 92 هـ',
          microLore:
              'عبر طارق بن زياد بسبعة آلاف مقاتل فخلّد الجبل اسمه عبر العصور.',
          fullStory:
              'عبر طارق بن زياد المضيق في رجب سنة 92 هـ بسبعة آلاف فارس معظمهم من الأمازيغ والعرب، وتحصّن عند الجبل المعروف حتى اليوم بجبل طارق استعداداً للمواجهة الفاصلة.',
        ),
        _stage(
          ch: 4,
          num: 3,
          title: 'معركة وادي لكة (شذونة)',
          hijriDate: 'رمضان 92 هـ',
          microLore:
              'صمد اثنا عشر ألف مسلم ثمانية أيام أمام جيش لذريق الجرار حتى تحقق النصر المبين.',
          fullStory:
              'أمدّ موسى بن نصير طارقاً بخمسة آلاف مقاتل، والتقى الجيشان في وادي لكة ثمانية أيام في رمضان 92 هـ، فانتصر المسلمون وتهاوت دولة القوط الظالمة.',
        ),
        _stage(
          ch: 4,
          num: 4,
          title: 'فتح قرطبة وطليطلة',
          hijriDate: '92–93 هـ',
          microLore:
              'تدفقت الفتوحات بقيادة طارق ومغيث الرومي فدخلت قرطبة وطليطلة عهد العدل الإسلامي.',
          fullStory:
              'سار مغيث الرومي نحو قرطبة وطارق نحو العاصمة طليطلة، وفُتحت المدن بشروط سمحة تضمن حرية السكان وتخفف عنهم أعباء الضرائب الجائرة التي أثقلتهم بها دولة القوط.',
          isLandmark: true,
        ),
        _stage(
          ch: 4,
          num: 5,
          title: 'عبور موسى بن نصير واستكمال الفتح',
          hijriDate: '93–95 هـ',
          microLore:
              'عبر موسى بن نصير ففتح إشبيلية وماردة والتقى بطارق في طليطلة لتوحيد الأندلس.',
          fullStory:
              'عبر القائد المخضرم موسى بن نصير في ثمانية عشر ألف مقاتل وفتح إشبيلية وماردة وسرقسطة، والتقى بطارق بن زياد ليرسّخا أركان الإدارة والأمن في ربوع الأندلس.',
          bossTitleId: 'title_conquest_ch4_b5',
          bossTitleName: 'فاتح المضيق والأندلس',
          bossScrollId: 'scroll_conquest_ch4_b5',
          bossScrollTitle: 'مخطوطة عبور طارق وملحمة وادي لكة',
        ),
        _stage(
          ch: 4,
          num: 6,
          title: 'عهد الولاة والسمح بن مالك',
          hijriDate: '95–138 هـ',
          microLore:
              'بُنيت القناطر والمدارس، وازدهر العمران في الأندلس بعناية عمر بن عبد العزيز وولاته.',
          fullStory:
              'أمر الخليفة الراشد الخامس عمر بن عبد العزيز بتحسين أحوال الأندلس وإعادة بناء قنطرة قرطبة على الوادي الكبير وتنظيم القضاء على يد الوالي العادل السمح بن مالك الخولاني.',
        ),
        _stage(
          ch: 4,
          num: 7,
          title: 'صقر قريش وتأسيس دولة قرطبة',
          hijriDate: '138 هـ',
          microLore:
              'وحّد عبد الرحمن الداخل الأندلس بعد سنوات الفرقة ووضع أسس جامع قرطبة العظيم.',
          fullStory:
              'نجح عبد الرحمن الداخل (صقر قريش) في توحيد الأندلس سنة 138 هـ، وأرسى دولة قوية مستقرة بدأت بتشييد جامع قرطبة الكبير الذي صار آية في الهندسة والجمال.',
          isLandmark: true,
        ),
        _stage(
          ch: 4,
          num: 8,
          title: 'قرطبة حاضرة العلم والمكتبات',
          hijriDate: '300–350 هـ',
          microLore:
              'أضاءت شوارع قرطبة ليلاً، وضمت مكتبة الحكم المستنصر أربعمائة ألف مجلد في شتى العلوم.',
          fullStory:
              'بلغت قرطبة ذروتها في عهد الناصر والمستنصر؛ فشُقّت الطرق المرصوفة وأُضيئت الشوارع، ووفد طلاب العلم من أوروبا يتعلمون الطب والفلك والرياضيات في جامعاتها.',
        ),
        _stage(
          ch: 4,
          num: 9,
          title: 'رواد العلوم والطب في الأندلس',
          hijriDate: 'القرن 4–5 هـ',
          microLore:
              'أبدع الزهراوي في الجراحة، وعباس بن فرناس في الطيران، والإدريسي في رسم خرائط العالم.',
          fullStory:
              'أخرجت الأندلس أعلاماً أناروا البشرية؛ كأبي القاسم الزهراوي أبي الجراحة الحديثة، وعباس بن فرناس رائد الطيران والبصريات، وابن حزم والشاطبي وابن رشد.',
        ),
        _stage(
          ch: 4,
          num: 10,
          title: 'تاج الحضارة الأندلسية الخالدة',
          hijriDate: 'إرث خالد عبر العصور',
          microLore:
              'اجتمع في الأندلس العلم والفن والعمارة والتسامح، فبقيت منارة تشهد بعظمة أمة اقرأ.',
          fullStory:
              'خاتمة رحلة الفتوحات الكبرى حيث تلتقي أصالة الرسالة في الحجاز بعدل الفاروق في القدس وعلم القيروان بإبداع قرطبة والزهراء، ليحمل أحفاد الصحابة مشعل المعرفة للأجيال.',
          isLandmark: true,
          bossTitleId: 'title_conquest_ch4_b10',
          bossTitleName: 'سلطان منارة قرطبة',
          bossScrollId: 'scroll_conquest_ch4_b10',
          bossScrollTitle: 'مخطوطة منارة قرطبة ورواد الأندلس',
        ),
      ],
    );
  }
}
