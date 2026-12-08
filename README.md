# ⚔️ معركة أحفاد الصحابة (Battle of Sahaba)
> **تطبيق مسابقات إسلامية وأطلس فتوحات وألغاز معرفية تفاعلية متعددة الأنماط | Islamic Trivia, Grand Historical Atlas & Multi-Mode Puzzle Battle — الإصدار `1.5.1+30`**

[![Flutter](https://img.shields.io/badge/Flutter-3.32.8-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.8.1-0175C2?logo=dart)](https://dart.dev)
[![Target Android](https://img.shields.io/badge/Target_SDK-36_(Android_16_Edge--to--Edge)-green.svg)](https://developer.android.com)
[![Tests](https://img.shields.io/badge/Tests-333%2F333_Passed_(100%25)-brightgreen.svg)](#)
[![Database](https://img.shields.io/badge/Supabase-37_Live_Migrations_(029a)-blue.svg)](#)
[![Admin Web](https://img.shields.io/badge/Admin_Web-41_ES_Modules_Live-purple.svg)](https://ahfad-alsahaba-adminweb.vercel.app)
[![Developer](https://img.shields.io/badge/Developer-Eng._Mohammed_Lutf-gold.svg)](#)

---

## 📖 نبذة عن اللعبة (About the Game)

**معركة أحفاد الصحابة** هي منصة ألعاب ومسابقات إسلامية ومعرفية ملحمية وتفاعلية تجمع بين إثارة التحدي وعمق المعرفة؛ تضم **«أطلس الفتوحات والتاريخ الإسلامي الكبير 2.5D» (`10` فصول تاريخية / `100` مرحلة / `300 ★` / `640` تحدياً متعدد الأنماط وشاشة الأطلس القاري الشعاعية)**، محرك الألغاز التفاعلية الـ `6`، **«واحة الألغاز والمعرفة»** المتنوعة (إسلاميات وتاريخ، علوم وفضاء، جغرافيا، لغة وأدب، ذكاء وثقافة عامة)، اللعب الفردي المتدرج (`100` مستوى مرن)، طور «تحدي اليوم الموحّد ومهام الأسبوع»، النزالات المباشرة عبر الإنترنت بحاجز نهاية مباراة ذري وإنقاذ مطابقة ثلاثي الطوابق، غرف التحدي الخاصة، محرك أشباح الصحابة، ديوان الأحفاد `v2`، الكتائب ومعركة الجمعة، الصداقات والمحادثات الخاصة الآمنة، الكبسولة العائمة للأذكار والإشعارات بالتوقيت المحلي (تعمل والتطبيق مغلق)، التحديث الديناميكي المزدوج `Play Core + Remote Config`، والبطولات الجماعية حتى `100` مشارك، مع منظومة تحكم سيادي (`26` ميزة + مصفوفة فردية ثلاثية الحالة) ولوحة ويب مستقلة على Vercel.

---

## ✨ المميزات الرئيسية (Key Features)

* **🌍 أطلس الفتوحات والتاريخ الإسلامي الكبير 2.5D (`Plan 13 v2` + `Plan 23` — `025a/b` + `029a`)**:
  * **شاشة «أطلس العالم الإسلامي الكبير» (`GrandIslamicAtlasScreen`):** خريطة قارية شعاعية على طراز الإدريسي تمتد من الأندلس والمغرب إلى سمرقند والسند والقسطنطينية بتكبير وسحب سلس وانتقال فوري لكل إقليم.
  * **`10` فصول تاريخية و`100` مرحلة (`300 ★` و`640` تحدياً متعدد الأنماط، `226` لغزاً تفاعلياً، `20` متقاطعة للزعماء، `20` مخطوطة تاريخية، `10` أطر ملكية إجرائية، `20` لقباً):** الحجاز، الشام والقدس، مصر والمغرب، الأندلس، العراق وفارس، ما وراء النهر وسمرقند، بلاد السند والملتان، بغداد وحواضر العلوم، تحرير القدس وحطين وعين جالوت، والقسطنطينية والآفاق البحرية — تعمل `100%` أوفلاين (`0 Bytes` استهلاك سحابي) مع محاكاة GPU افتراضية (`ListView.builder`) وربط `Gzip CDN`.
* **🧩 محرك الألغاز التفاعلية الـ `6` + «واحة الألغاز والمعرفة» (`Plan 22` — `028a`)**:
  * **6 أنماط تفاعلية إلى جانب الاختيار المتعدد (`MCQ`):** عجلة الحروف الساحبة (تتبّع `nodeIndex` للحروف المكررة + شريط معاينة حي متصل)، الكلمات المتقاطعة المصغّرة (`5×5` RTL ببنك حروف مدمج)، تركيب الكلمة من البلاطات، ترتيب الآيات والأحداث، وصل الأزواج الذكي، وبطاقات السحب السريع (`صح أم خطأ`).
  * **«واحة الألغاز والمعرفة» (`18` مرحلة / `60` لغزاً):** رحلة معرفية شاملة تغطي العلوم والفضاء، الجغرافيا، اللغة والأدب، الذكاء والثقافة العامة، والإسلاميات والتاريخ، مع لغز يومي ومزامنة سحابية بصف واحد لكل لاعب (`puzzle_oasis_progress`).
* **🕌 أقسام معرفية متنوعة ومكتبة إسلامية هجينة (`023` + `026`)**:
  * القرآن الكريم، الحديث الشريف، السيرة النبوية، الفقه الإسلامي، التاريخ الإسلامي، والعقيدة الإسلامية (`600+` سؤال محلي مدقق + حزم `Gzip CDN` المضغوطة مع `Delta Prefetch` بتوفير `~98%` من Egress).
  * مكتبة إسلامية هجينة ببنية هرمية من `3` مستويات (`Section -> sub_sections -> items`) قابلة للاستيراد الجماعي والتحديث السحابي الفوري.
* **👑 منظومة المجد الـ 100 مستوى، 6 ميادين، وسوق الفرسان (`Delta CMS`)**:
  * سلم تصاعدي من `100` مستوى و`10` ألقاب تاريخية، و`6` ميادين تنافسية بدرع حماية `800` كأس، وسوق فرسان ديناميكي (ثيمات، أطر إجرائية، أوسمة، وقدرات تكتيكية).
* **⚔️ أنماط اللعب والتحديات المتعددة المحصّنة (`027d/027e/027f`)**:
  * **التحدي الفردي المستمر + تحدي اليوم الموحّد ومهام الأسبوع** بإقلاع فوري (`0ms Local-First SWR`) وملفات `Baseline Profiles`.
  * **المواجهة المباشرة عبر الإنترنت (`Supabase Realtime & Atomic FOR UPDATE RPCs`)** مع مطابقة ثلاثية الطوابق، حاجز نهاية مباراة ذري يمنع تضارب الفائزين، إعادة النزال الذرية، وغرف خاصة برمز `PIN` سداسي مع تطبيع الأرقام العربية والفارسية.
  * **محرك أشباح الصحابة (`Ghost Replay Engine`)** و**اللعب الجماعي المحلي (`Nearby & Bluetooth`)** المتوافق مع Android 7–16.
* **✨ الأذكار والتنبيهات الذكية والتطبيق مغلق (`Plan 12+` + `M38`)**:
  * **الكبسولة العائمة من يمين الشاشة (Android 8–16، `Zero-FGS`):** تعمل والتطبيق مغلق عبر `AlarmManager` مع `WindowContext` وسقف أمان ضد `ANR` وإعادة محاولة عند قفل الشاشة ودعم `QUICKBOOT_POWERON`.
  * **الإشعارات اليومية بالتوقيت المحلي (`5` مواعيد + الجمعة):** بأيقونة `drawable/ic_stat_notification` محمية من R8 وقواعد `Gson TypeToken` لـ R8 Full Mode وتعافي ذاتي عند تغيّر المنطقة الزمنية، بالإضافة لودجت أندرويد «مخطوطة اليوم» وبطاقات المشاركة الملكية.
* **🛡️ المنظومة الاجتماعية والرقابة الأخلاقية (`Plan 10/11/17` — `027a/027b/027c`)**:
  * **ديوان الأحفاد `v2`** (ردود، تفاعلات، إعلان مثبّت، وموسوعة أخلاق ديناميكية بقائمة بيضاء)، **دردشة الكتائب ومعركة الجمعة**، **الصداقات والمحادثات الخاصة (`14d/30d TTL`, `0` اتصالات خاملة)**، **البطولات الحية (`100` مشارك)**، **البريد الملكي**، و**وضع المعلم الحكيم**.
* **🎛️ منظومة التحكم السيادي ولوحة الويب (`admin_web/` — `41` وحدة ES Modules على Vercel)**:
  * `26` علماً سيادياً (`+puzzle_oasis`, `+multi_mode_puzzles`)، التحديث الاختياري المزدوج (`Play Core + Remote Config`)، مدقّق JSON الجماعي للألغاز وتقاطعات الكلمات المتقاطعة، مصفوفة صلاحيات فردية ثلاثية الحالة + `4` قوالب، `bypass_maintenance`، مختبر الجمل الأخلاقي، ومركز رقابة المالك الحصري للمحادثات الخاصة والكتائب داخل التطبيق والويب بدون أي `service_role`.
* **📱 معايير الجودة والتوافق مع Google Play 2025–2026**:
  * توافق تام مع `Target SDK 36` و`Android 15/16 Edge-to-Edge` والشاشات الضيقة (`360dp`)، صوتيات `100%` خالية من المعازف + نبض حسي أصلي `HapticService`، دمج تقدم الضيوف بـ `GREATEST`، وحجم تنزيل فعلي فائق الرشاقة (`AAB = 48.50 MB` / `arm64 APK = 24.30 MB`).

---

## 🛠️ البنية التقنية (Tech Stack)

* **إطار العمل (Framework)**: Flutter SDK 3.32.8 / Dart SDK 3.8.1 (`367` ملفاً • `0` God Files • `UI_OVER_400 = 0`)
* **قاعدة البيانات والسحابة (Backend)**: Supabase (PostgreSQL 15 + `37` ترحيلاً حياً حتى `029a` + `38` جدولاً محمياً بـ `RLS` + `142` دالة بـ `0 Overloads` + `Realtime Broadcast & REST httpSend`)
* **المصادقة والتحديث (Auth & Play Core)**: Google Sign-In, `supabase_flutter`, `in_app_update` (`DynamicInAppUpdateService`), `package_info_plus`
* **التخزين المحلي والملفات (Local & Offline)**: `SharedPreferences` + `Gzip CDN (.json.gz)` + `Delta Cache`
* **لوحة الإدارة الويب (`admin_web/`)**: Static HTML5 RTL / CSS3 / `41` وحدة `Native ES Modules` (`JS_OVER_350 = 0`) منشورة حياً على Vercel + `serve.py` لـ Windows

---

## 🚀 التشغيل والتطوير (Getting Started)

1. **استنساخ المستودع وتركيب الحزم:**
   ```bash
   git clone https://github.com/mohammed-lutf7999/ahfad-alsahaba.git
   cd ahfad-alsahaba
   flutter pub get
   ```

2. **فحص الجودة والاختبارات (`333/333` اختباراً آلياً بنسبة 100%):**
   ```bash
   flutter analyze --no-pub lib test
   flutter test --no-pub -j 4
   ```

3. **تشغيل لوحة الإدارة على الويب محلياً (Windows/Linux/macOS):**
   ```bash
   python admin_web/serve.py
   ```
   ثم افتح `http://localhost:8080/` (أو اللوحة الحية على `https://ahfad-alsahaba-adminweb.vercel.app`).

4. **بناء حزم الإنتاج الرسمية المموّهة (`1.5.1+30`) وأرشفة `mapping.txt`:**
   ```bash
   # حزمة المتجر الرسمية (AAB) مع فصل رموز التصحيح
   flutter build appbundle --release --tree-shake-icons --obfuscate --split-debug-info=build/debug-info/v1.5.1+30

   # حزمة التجربة المباشرة (APK arm64)
   flutter build apk --release --target-platform android-arm64 --tree-shake-icons --obfuscate --split-debug-info=build/debug-info/v1.5.1+30-apk
   ```
   *(ملاحظة إلزامية حسب `AGENTS.md` #5: تُؤرشف `build/app/outputs/mapping/release/mapping.txt` ورموز Dart في `build/debug-info/vX.Y.Z+BUILD/` و`.release_archives/vX.Y.Z+BUILD/` بعد كل بناء متجر).*

---

## 📚 المراجع والتوثيق الهندسي

* سجل الحالة الكامل والتحديثات الحية (`1.5.1+30`): [`PROJECT_STATUS.md`](./PROJECT_STATUS.md)
* التقرير الهندسي والتدقيقي المرجعي (`v1.4.2+28`): [`docs/reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md`](./docs/reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md)
* فهرس الخطط التطويرية وخارطة الطريق (`Plan 22–23` مكتملة + `Plans 24, 19, 18, 14, 16`): [`docs/development_plans/README.md`](./docs/development_plans/README.md)
* مرآة مخطط Supabase الحتمية (`142` دالة): [`supabase/schema/FUNCTIONS_INDEX.md`](./supabase/schema/FUNCTIONS_INDEX.md)
* دليل المعمارية والمميزات التفصيلي: [`ARCHITECTURE_AND_FEATURES.md`](./ARCHITECTURE_AND_FEATURES.md)
* دستور التنفيذ الهندسي الصارم: [`AGENTS.md`](./AGENTS.md)

---

## 👨‍💻 المطور (Developer)
* **تطوير وإشراف**: **المهندس محمد لطف (Eng. Mohammed Lutf)**
* **حقوق النشر**: © 2026 جميع الحقوق محفوظة.
