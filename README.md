# ⚔️ معركة أحفاد الصحابة (Battle of Sahaba)
> **تطبيق مسابقات إسلامية وتحديات معرفية تفاعلية | Islamic Trivia & Knowledge Battle Game — الإصدار `1.4.2+28`**

[![Flutter](https://img.shields.io/badge/Flutter-3.32.8-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.8.1-0175C2?logo=dart)](https://dart.dev)
[![Target Android](https://img.shields.io/badge/Target_SDK-36_(Android_16_Edge--to--Edge)-green.svg)](https://developer.android.com)
[![Tests](https://img.shields.io/badge/Tests-305%2F305_Passed_(100%25)-brightgreen.svg)](#)
[![Database](https://img.shields.io/badge/Supabase-35_Live_Migrations_(027f)-blue.svg)](#)
[![Admin Web](https://img.shields.io/badge/Admin_Web-41_ES_Modules_Live-purple.svg)](https://ahfad-alsahaba-adminweb.vercel.app)
[![Developer](https://img.shields.io/badge/Developer-Eng._Mohammed_Lutf-gold.svg)](#)

---

## 📖 نبذة عن اللعبة (About the Game)

**معركة أحفاد الصحابة** هي منصة ألعاب ومسابقات إسلامية ملحمية وتفاعلية تجمع بين إثارة التحدي وعمق المعرفة الشرعية والتاريخية؛ تضم خريطة الفتوحات التفاعلية 2.5D، اللعب الفردي المتدرج (`100` مستوى مرن)، طور «تحدي اليوم الموحّد ومهام الأسبوع»، النزالات المباشرة عبر الإنترنت بحاجز نهاية مباراة ذري وإنقاذ مطابقة ثلاثي الطوابق، غرف التحدي الخاصة، محرك أشباح الصحابة، ديوان الأحفاد `v2`، الكتائب ومعركة الجمعة، الصداقات والمحادثات الخاصة الآمنة، الكبسولة العائمة للأذكار والإشعارات بالتوقيت المحلي (تعمل والتطبيق مغلق)، والبطولات الجماعية حتى `100` مشارك، مع منظومة تحكم سيادي (`24` ميزة + مصفوفة فردية ثلاثية الحالة) ولوحة ويب مستقلة على Vercel.

---

## ✨ المميزات الرئيسية (Key Features)

* **🗺️ خريطة الفتوحات التفاعلية 2.5D («طاولة القائد» — `025a/025b`)**:
  * `4` فصول تاريخية و`40` مرحلة و`256` سؤالاً و`3` شيدرز إجرائية وقارئ مخطوطات، مع توحيد الثيمات على `40/40` شاشة (`100%`).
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
  * `24` علماً سيادياً، مصفوفة صلاحيات فردية ثلاثية الحالة + `4` قوالب، `bypass_maintenance`، مختبر الجمل الأخلاقي، ومركز رقابة المالك الحصري للمحادثات الخاصة والكتائب داخل التطبيق والويب بدون أي `service_role`.
* **📱 معايير الجودة والتوافق مع Google Play 2025–2026**:
  * توافق تام مع `Target SDK 36` و`Android 15/16 Edge-to-Edge` والشاشات الضيقة (`360dp`)، صوتيات `100%` خالية من المعازف + نبض حسي أصلي `HapticService`، دمج تقدم الضيوف بـ `GREATEST`، وحجم تنزيل فعلي من المتجر **`~12.03 MB`** فقط (`arm64-v8a`).

---

## 🛠️ البنية التقنية (Tech Stack)

* **إطار العمل (Framework)**: Flutter SDK 3.32.8 / Dart SDK 3.8.1 (`338` ملفاً • `0` God Files • `UI_OVER_400 = 0`)
* **قاعدة البيانات والسحابة (Backend)**: Supabase (PostgreSQL 15 + `35` ترحيلاً حياً حتى `027f` + `37` جدولاً محمياً بـ `RLS` + `139` دالة بـ `0 Overloads` + `Realtime Broadcast & REST httpSend`)
* **المصادقة والتحديث (Auth & Play Core)**: Google Sign-In, `supabase_flutter`, `in_app_update`, `package_info_plus`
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

2. **فحص الجودة والاختبارات (`305/305` اختباراً آلياً بنسبة 100%):**
   ```bash
   flutter analyze --no-pub lib test
   flutter test --no-pub -j 4
   ```

3. **تشغيل لوحة الإدارة على الويب محلياً (Windows/Linux/macOS):**
   ```bash
   python admin_web/serve.py
   ```
   ثم افتح `http://localhost:8080/` (أو اللوحة الحية على `https://ahfad-alsahaba-adminweb.vercel.app`).

4. **بناء حزم الإنتاج الرسمية المموّهة (`1.4.2+28`) وأرشفة `mapping.txt`:**
   ```bash
   # حزمة المتجر الرسمية (AAB) مع فصل رموز التصحيح
   flutter build appbundle --release --tree-shake-icons --obfuscate --split-debug-info=build/debug-info/v1.4.2+28

   # حزمة التجربة المباشرة (APK arm64)
   flutter build apk --release --target-platform android-arm64 --tree-shake-icons --obfuscate --split-debug-info=build/debug-info/v1.4.2+28-apk
   ```
   *(ملاحظة إلزامية حسب `AGENTS.md` #5: تُؤرشف `build/app/outputs/mapping/release/mapping.txt` ورموز Dart في `build/debug-info/vX.Y.Z+BUILD/` و`.release_archives/vX.Y.Z+BUILD/` بعد كل بناء متجر).*

---

## 📚 المراجع والتوثيق الهندسي

* سجل الحالة الكامل والتحديثات الحية (`1.4.2+28`): [`PROJECT_STATUS.md`](./PROJECT_STATUS.md)
* التقرير الهندسي والتدقيقي الشامل وتقييم الكفاءة والسرعة والتوفير (`v1.4.2+28`): [`docs/reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md`](./docs/reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md)
* فهرس الخطط التطويرية وخارطة الطريق: [`docs/development_plans/README.md`](./docs/development_plans/README.md)
* مرآة مخطط Supabase الحتمية (`139` دالة): [`supabase/schema/FUNCTIONS_INDEX.md`](./supabase/schema/FUNCTIONS_INDEX.md)
* دليل المعمارية والمميزات التفصيلي: [`ARCHITECTURE_AND_FEATURES.md`](./ARCHITECTURE_AND_FEATURES.md)
* دستور التنفيذ الهندسي الصارم: [`AGENTS.md`](./AGENTS.md)

---

## 👨‍💻 المطور (Developer)
* **تطوير وإشراف**: **المهندس محمد لطف (Eng. Mohammed Lutf)**
* **حقوق النشر**: © 2026 جميع الحقوق محفوظة.
