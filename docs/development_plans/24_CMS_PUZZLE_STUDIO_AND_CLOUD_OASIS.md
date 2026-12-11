# 🧩 الخطة 24 (`v1.5.2+31` • `M48`–`M50` + الترحيل الحي `030`): استوديو الألغاز المرئي، المراحل السحابية لواحة الألغاز والأطلس، والتكامل الإداري الشامل

> **الإصدار المستهدف والمنفّذ:** `1.5.2+31` (`versionCode = 31`, `versionName = "1.5.2"`)  
> **الترحيل السحابي:** [`030_cms_puzzle_studio_and_oasis_cloud.sql`](../../supabase/migrations/030_cms_puzzle_studio_and_oasis_cloud.sql) — **✅ مطبّق ومختبر حياً على Supabase (`LIVE_030_SMOKE_PASSED`, `0 Overloads`, `0` تحذيرات RLS جديدة)**  
> **نطاق التنفيذ:** `admin_web/` (`44` وحدة `Native ES Modules`, `JS_OVER_350 = 0`) + لوحة إدارة الجوال + `PuzzleOasisService` + `CmsCacheService` + `3` لوحات فنية مخصّصة (`ch5`, `ch7`, `ch8` `WebP 720×1290`).

---

## 1️⃣ اللوحات الفنية الأصلية المخصّصة للأقاليم (`ch5`, `ch7`, `ch8`)

تم توليد وفحص وضغط `3` لوحات خرائط `2.5D` بأسلوب الحبر والألوان المائية على الرق التاريخي بدقة **`720×1290` (`WebP`)** خالية تماماً من النصوص والأشخاص والكائنات الحية مع مسار متعرّج واضح لعقد المراحل العشر:
1. **`ch5_iraq_persia_biome.webp` (`224 KB`):** دجلة والفرات وجسور الحجر وبساتين نخيل سواد العراق وإيوان المدائن وسفوح جبال زاغروس.
2. **`ch7_sindh_indus_biome.webp` (`190 KB`):** ساحل بحر العرب عند الديبل، نهر مهران (السند) وضفافه الخضراء، وحصون وقباب الملتان الذهبية.
3. **`ch8_baghdad_golden_age_biome.webp` (`228 KB`):** نهر دجلة وحدائقه الهندسية، مدينة بغداد المدورة وبيت الحكمة، ومرصد فلكي تعلوه كرة ذات حلقات وإسطرلاب.
- **إجمالي حجم `assets/images/conquest/` بالكامل (`10` فصول + `4` أيقونات):** **`1.71 MB`** (`< 2.00 MB`).

---

## 2️⃣ الترحيل السحابي الحي `030_cms_puzzle_studio_and_oasis_cloud.sql`

1. **بذر الأقسام الـ `11` (`Additive-Only`):**
   - إدراج `puzzle_oasis` («واحة الألغاز والمعرفة»، `18` مرحلة مبدئية قابلة للتوسع حتى `100`) و`campaign_ch1`..`campaign_ch10` («أطلس الفتوحات 1..10») في `public.quiz_categories` بـ `ON CONFLICT (id) DO UPDATE` مع الحفاظ على `pack_version` و`level_overrides` و`is_visible`.
2. **درع التوافق الخلفي الكامل مع `v1.3.1`–`v1.5.1` (`v1.4.2+28` على المتجر):**
   - تستبعد كلٌّ من `get_cms_bundle` و`get_cms_bundle_v2` (بنفس التوقيع `0 Overloads`) قسم `puzzle_oasis` من مصفوفتَي `quiz_categories` و`quiz_questions` التقليديتين فلا يظهر كبلاطة سابعة في `CategoriesScreen` على الإصدارات السابقة ولا يسبّب `RangeError` عند وجود ألغاز بـ `0` خيارات.
   - تُمرّر `get_cms_bundle_v2` حقلي `oasis_category` و`oasis_questions` الإضافيين ليستقبلهما عميل `v1.5.2+31` (`cache_schema_version = 4`) في نفس الطلب الشبكي الوحيد (`0` طلبات إضافية).
3. **ملخص الواحة في ملف اللاعب الإداري (`admin_get_player_detail` — `0 Overloads`):**
   - إرجاع كائن `oasis_summary` (`highest_unlocked_stage`, `total_stars`, `completed_stages_count`, `total_puzzles_solved`, `daily_puzzle_streak`, `last_daily_puzzle_date`, `updated_at`) من `public.puzzle_oasis_progress`.
4. **اكتمال المصفوفة الفردية الـ `26` علماً (`admin_upsert_player_permissions_v2` — `0 Overloads`):**
   - إضافة `'puzzle_oasis'` و`'multi_mode_puzzles'` إلى `v_allowed_keys`.

---

## 3️⃣ سد الفجوات الخمس في `admin_web` ولوحة الجوال ومحرك الواحة

| # | الفجوة السابقة | الحل الهندسي المنفّذ في الخطة `24` (`v1.5.2+31`) | الملفات الرئيسية |
| :-: | :--- | :--- | :--- |
| **1** | قراءة `PuzzleOasisService` لملف `oasis_core_pack.json` المحلي فقط وعدم وجود `puzzle_oasis` و`campaign_ch1..10` في `quiz_categories`. | ترقية `PuzzleOasisService` و`CmsCacheSnapshot` لدمج حزم `Gzip CDN` (`QuestionPackCacheService`) والأسئلة السحابية (`oasis_questions`) وقواعد الإخفاء فوق المراحل الـ `18` المدمجة وتوليد مراحل سحابية جديدة (`19..100`) تلقائياً بـ `0ms` مع عزلها عن `CategoriesScreen`. | `lib/data/models/cms_models.dart`<br>`lib/data/services/puzzle_oasis_service.dart`<br>`lib/logic/game_controller.dart` |
| **2** | اقتصار قائمة المستورد الجماعي في الويب على الأقسام الـ `6` التقليدية. | تنظيم القوائم المنسدلة بـ `<optgroup>` تشمل الأقسام الرئيسية، `puzzle_oasis`، و`campaign_ch1..ch10`، وتمرير `targetCategoryId` ودعم صيغة `{ "stages": [...] }` بجانب `{ "levels": {...} }` و`[...]`. | `admin_web/js/modules/{bulk_json_importer_view,bulk_json_importer,bulk_json_validator}.js` |
| **3** | اقتصار نموذج إضافة/تعديل السؤال المفرد في الويب على `MCQ` بـ `4` خيارات فقط. | بناء **استوديو الألغاز المرئي (`Puzzle Studio`)** في `3` وحدات معيارية (`<= 350` سطراً للوحدة) يدعم الأنماط التفاعلية الـ `6` + `MCQ`، مع معاينة حية ثنائية الأبعاد وفحص فوري لتقاطعات الكلمات المتقاطعة وتوليد تلقائي للحروف المبعثرة وخيارات `MCQ` الاحتياطية. | `admin_web/js/modules/{puzzle_studio_view,puzzle_studio_serializer,puzzle_studio_editor,cms_quiz,cms_quiz_view,cms_question_browser_view}.js` |
| **4** | غياب تقدم اللاعب في «واحة الألغاز والمعرفة» عن بطاقة فحص اللاعب الإدارية. | عرض `oasis_summary` (المرحلة، النجوم، المراحل المكتملة، الألغاز المحلولة، والسلسلة اليومية) في كلٍّ من `admin_web` ولوحة إدارة الجوال (`360dp RTL`). | `admin_web/js/modules/tab_players_view.js`<br>`lib/data/models/control/admin_player_dossier_models.dart`<br>`lib/ui/screens/admin/players/player_dossier_card.dart` |
| **5** | اشتراط مستورد الجوال `AdminBulkPackManagerScreen` لـ `4` خيارات دائماً وعدم تمرير `question_type` و`puzzle_payload`. | بناء `BulkPuzzlePayloadValidator` وترقية `BulkQuestionJsonValidator` و`BulkCategoryConfigCard` و`AdminBulkPackManagerScreen` و`AdminCmsQuizMixin` لدعم الأنماط الـ `6` وفحص تقاطعات المتقاطعة وقواعد `0` خيارات في `puzzle_oasis`. | `lib/data/services/admin/{bulk_puzzle_payload_validator,bulk_question_json_validator,admin_cms_quiz_mixin}.dart`<br>`lib/ui/screens/admin/{admin_bulk_pack_manager_screen,bulk/bulk_category_config_card}.dart` |
