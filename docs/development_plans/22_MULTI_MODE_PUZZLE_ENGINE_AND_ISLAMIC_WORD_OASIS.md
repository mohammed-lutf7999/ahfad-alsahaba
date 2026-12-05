# 🧩 الخطة `22` — محرّك الأسئلة متعدد الأنماط (Multi-Mode Puzzle Engine)، «واحة الألغاز والكلمات الإسلامية»، والتحديث التلقائي الذكي

> **رقم الخطة:** `22` (الامتداد الإبداعي الأول بعد `v1.4.2+28`)  
> **الإصدار المستهدف:** **`v1.5.0+29`**  
> **الترحيل السحابي المخطط:** `028a_multi_mode_puzzles_and_oasis.sql` و`028b_puzzle_oasis_rpc_and_cdn.sql` (`100% Additive-Only` — توافق خلفي كامل مع `1.3.1+25` ← `1.4.2+28`)  
> **المعالم الهندسية:** **`M39`** ← **`M42`**  
> **معيار الجودة الإلزامي:** دستور `AGENTS.md` • `UI_OVER_400 = 0` • `JS_OVER_350 = 0` • `0 Overloads` • `360dp RTL` • توافق كامل مع الثيمات الأربعة (`AppCustomTheme`) و`Target SDK 36` و`0` أذونات محظورة  
> **كبير المهندسين:** م. محمد لطف  

---

## 1️⃣ الرؤية الاستراتيجية ولماذا هذه الخطة هي الأولوية القصوى

تطبيقات المسابقات التي تعتمد على «4 خيارات متعددة فقط» تعاني عادةً من تراجع التفاعل بعد 5–7 دقائق بسبب التشابه الميكانيكي. في المقابل، الألعاب الثقافية العربية والعالمية الأعلى احتفاظاً بالمستخدمين (مثل *كلمات كراش* و*الكلمات المتقاطعة اليومية* و*Duolingo*) تحقق **معدل عودة يومية أعلى بـ `2.5× – 3×`** عبر **تنويع أسلوب التفاعل الحسي والذهني** داخل نفس الجلسة.

تهدف **الخطة `22`** إلى بناء **محرّك أسئلة وألغاز متعدد الأنماط (`Polymorphic Puzzle Engine`)** يندمج بسلاسة في:
1. **«واحة الألغاز والكلمات الإسلامية» (قسم جديد مخصّص للألغاز المتدرجة ولغز اليوم المتقاطع).**
2. **جميع مراحل خريطة الفتوحات 2.5D الحالية والمستقبلية (`Ch1–Ch4` الـ `40` مرحلة فوراً في `v1.5.0+29` ثم `Ch5–Ch10` في الخطة `23`)** بالإضافة إلى **الأقسام الفردية (`QuizScreen`) وتحدي اليوم الموحّد** — عبر `PuzzleStageDispatcher` الموحّد دون المساس بنجوم اللاعبين المحفوظة أو نزالات الأونلاين التنافسية.
3. **نظام التحديث التلقائي المزدوج (`InAppUpdate.checkForUpdate()` + `app_release_config`)** لإلغاء الحاجة للتحديث اليدوي لرقم الإصدار بعد موافقة Google Play.

---

## 2️⃣ المعمارية التقنية لمحرّك الأنماط الستة (`Polymorphic Question Engine`)

```mermaid
flowchart TD
    CMS["Gzip CDN Pack (.json.gz) + Local Assets"] --> Parser["QuestionParser (Backward-Compatible)"]
    Parser --> QModel["Question Model (questionType + puzzlePayload)"]
    QModel --> Dispatcher["PuzzleStageDispatcher Widget"]
    Dispatcher -->|mcq| MCQ["McqQuestionView (الحالي 4 خيارات)"]
    Dispatcher -->|word_wheel| Wheel["WordWheelCanvas (عجلة توصيل الحروف - كلمات كراش)"]
    Dispatcher -->|mini_crossword| Cross["MiniCrosswordGrid (شبكة متقاطعة 5×5)"]
    Dispatcher -->|letter_tiles| Tiles["LetterTilesRack (تركيب الحروف المبعثرة)"]
    Dispatcher -->|sequence_order| Seq["VerseSequenceBuilder (أكمل الآية/الحديث بالمقاطع)"]
    Dispatcher -->|match_pairs| Pairs["MatchPairsBoard (وصل الأزواج السريع 4×4)"]
    Dispatcher -->|true_false_swipe| Swipe["TrueFalseSwipeCard (صح/خطأ بالسحب السريع)"]
    Wheel & Cross & Tiles --> Norm["ArabicPuzzleNormalizer (توحيد الهمزات والتشكيل)"]
    Wheel & Cross & Tiles & Seq & Pairs & Swipe --> Feedback["HapticService + VocalAcoustics + HintEconomy"]
```

### أ. مواصفات الأنماط السبعة (النمط الأصلي + 6 أنماط جديدة)

| `questionType` | الاسم العربي | آلية اللعب والواجهة (360dp RTL) | وسائل التلميح (اقتصاد الدنانير) |
| :--- | :--- | :--- | :--- |
| **`mcq`** | اختيار متعدد (الحالي) | 4 أزرار ملكية مع شريط وقت ووسائل المساعدة الحالية | حذف إجابتين / تجميد الوقت |
| **`word_wheel`** | **عجلة توصيل الحروف (أسلوب كلمات كراش ✍️)** | عجلة ذهبية دائرية من `4–8` حروف عربية في الأسفل + خانات حروف الكلمة بالأعلى؛ يمرّر اللاعب إصبعه بمسار متوهج (`CustomPainter`) لتوصيل الحروف مع نبض حسي خفيف لكل حرف | **كشف حرف** (`15` ديناراً) • **خلط العجلة** (مجاني) |
| **`mini_crossword`** | **الكلمات المتقاطعة المصغّرة (`5×5` / `6×6` 🏛️)** | شبكة مربعات متقاطعة تضم `3–5` كلمات عربية حول موضوع واحد (مثلاً *العشرة المبشرون* أو *غزوات النبي ﷺ*) مع بطاقة التلميح النشط بالأعلى ولوحة حروف مختارة بالأسفل (بلا كيبورد مزعج يغطي الشاشة!) | **كشف خانة** (`15` ديناراً) • **كشف كلمة** (`40` ديناراً) |
| **`letter_tiles`** | **تركيب الحروف المبعثرة (🧩)** | مربعات إجابة فارغة بالأعلى + `8–12` بلاطة حرف عربي مبعثرة بالأسفل (مع `2–3` حروف تمويهية) ينقرها اللاعب بالترتيب | **إزالة حرفين تمويهيين** (`15` ديناراً) • **تثبيت حرف** (`20` ديناراً) |
| **`sequence_order`** | **أكمل الآية / الحديث / المقولة (📜)** | نص آية أو حديث شريف أو مقولة سلف مقسّمة إلى `4–5` مقاطع ذهبية مبعثرة ينقرها اللاعب بالترتيب الصحيح لإعادة بنائها مع عرض المصدر والتخريج فور الإتمام | **تثبيت المقطع التالي** (`20` ديناراً) |
| **`match_pairs`** | **وصل الأزواج السريع (🔗)** | عمودان (`4` بطاقات يميناً ↔ `4` بطاقات يساراً) في مؤقت `25` ثانية؛ ينقر اللاعب بطاقة من اليمين ثم ما يطابقها من اليسار فتتصل بخيط ضوئي وتختفي بتأثير مذهب | **كشف زوج صحيح** (`20` ديناراً) |
| **`true_false_swipe`** | **صح أم خطأ بالسحب السريع (⚡)** | بطاقة مخطوطة فاخرة تنزلق يميناً (`✅ معلومة صحيحة`) أو يساراً (`❌ معلومة خاطئة`) خلال `8` ثوانٍ مع إمكانية النقر المباشر لمن يفضّل اللمس، وتصحيح فوري للمعلومة | تبطئة المؤقت / درع محاولة |

### ب. محرّك تطبيع النص العربي الصارم (`ArabicPuzzleNormalizer`)
لتفادي إحباط اللاعب بسبب فروق الإملاء العربية مع الحفاظ على جمال اللغة العربية الفصحى:
1. **للعرض البصري:** تُعرض الآيات والأحاديث والأسماء بالتشكيل الكامل الأنيق وخط `Cairo` واضح القراءة.
2. **لمنطق التحقق (`normalizeForMatch`):**
   - تجريد الحركات (`َ ً ُ ٌ ِ ٍ ْ ّ`) والتطويل (`ـ`).
   - توحيد الألف (`أ / إ / آ / ٱ` ← `ا`) وتوحيد الألف المقصورة والياء في نهاية الكلمة عند الحاجة (`ى` ↔ `ي` القابل للضبط لكل لغز) والتاء المربوطة والهاء (`ة` ↔ `ه`).
   - قبول قائمة إجابات بديلة مصرح بها في `puzzlePayload.acceptedAnswers` (مثلاً: `خالد` أو `خالد بن الوليد`).

### ج. عقد البيانات الموحّد (`Question` & `puzzle_payload` — 100% متوافق خلفياً)
```json
{
  "id": "oasis_ww_001",
  "categoryId": "puzzle_oasis",
  "levelNumber": 1,
  "questionType": "word_wheel",
  "questionText": "صحابي جليل لُقّب بسيف الله المسلول وقاد المسلمين في اليرموك",
  "options": ["خالد", "عمرو", "سعد", "أبو عبيدة"],
  "correctAnswerIndex": 0,
  "explanation": "خالد بن الوليد رضي الله عنه، لقّبه النبي ﷺ بسيف الله المسلول في غزوة مؤتة.",
  "syncScope": "solo_only",
  "puzzlePayload": {
    "targetWord": "خالد",
    "wheelLetters": ["خ", "ا", "ل", "د", "ب", "ر"],
    "acceptedAnswers": ["خالد"],
    "bonusWords": ["خال", "دار", "برد"],
    "hintLetterIndices": [0, 3]
  }
}
```
> **ميزة التوافق الخلفي الذهبية:** لاحظ وجود `options` و`correctAnswerIndex` الاحتياطيين أو عزل ألغاز `questionType != 'mcq'` بـ `syncScope = 'solo_only'` و`min_client_version = 29` في حزم `Gzip CDN` — فلا ينهار أي لاعب على `1.3.1+25` أو `1.4.2+28` أبداً!

---

## 3️⃣ الهوية البصرية، تجربة المستخدم، والتوافق الكامل مع الثيمات الأربعة (`UI/UX Excellence`)

1. **التكيف الآلي الكامل مع `AppCustomTheme.of(context)` (`4/4` ثيمات + الثيمات السحابية):**
   - **الأندلسي المذهب (`andalusianGold`)**: عجلة حروف بحلقة ذهبية منقوشة وخيط توصيل ضوئي بلون `sovereignAccent`.
   - **الراية الزمردية (`emeraldBanner`)**: بلاطات حروف بعمق زمردي وتوهج أخضر ملكي عند الإكمال.
   - **شهب بدر (`badrMeteors`)**: مسار توصيل سماوي متلألئ على خلفية ليلية عميقة `deepBackground`.
   - **عقيق اليرموك (`yarmoukCarnelian`)**: إطار عقيقي دافئ مع توهج ذهبي حاسم.
2. **الانضباط الصارم لـ `360dp RTL` و`Edge-to-Edge` (Android 15/16):**
   - عدم استخدام لوحة مفاتيح النظام إطلاقاً في أي لغز (كل الألغاز تعمل ببلاطات/عجلة مدمجة داخل الشاشة) ← **صفر مشاكل `Insets` أو تغطية الكيبورد أو اختلاف لوحات المفاتيح!**
   - كل شاشة وودجة محمية بـ `SafeArea` و`LayoutBuilder` وتُقسَّم لملفات صغيرة **`<= 400` سطر**.
   - احترام `MediaQuery.disableAnimationsOf(context)` على الأجهزة الاقتصادية وعزل الرسم الإجرائي (`WordWheelPainter`) بـ `RepaintBoundary`.
3. **الصوتيات والنبض الحسي (`Plan 15`):**
   - صوت نقر خشبي/حبري لطيف يتدرّج نغمياً (بدون معازف — `100%` مؤثرات طبيعية) مع كل حرف يُوصَل في العجلة + نبضة خفيفة من `HapticService.instance.tap()` + احتفال مهيب عند إكمال الكلمة أو الشبكة.
4. **أمان التمرير واللمس (`Gesture Arena`):**
   - قفل `NeverScrollableScrollPhysics` حول منطقة عجلة الحروف `WordWheelCanvas` لمنع تضارب السحب مع تمرير الصفحة أو إيماءات الرجوع الجانبية في Android 15/16 (بهامش أمان `>= 24dp` من حافتي الشاشة!).

---

## 4️⃣ البنية السحابية الموفّرة (`028a` / `028b` — صفر إرهاق لـ Supabase)

1. **توسيع جدول `public.quiz_questions` (Additive-Only):**
   - `question_type TEXT NOT NULL DEFAULT 'mcq' CHECK (question_type IN ('mcq','word_wheel','mini_crossword','letter_tiles','sequence_order','match_pairs','true_false_swipe'))`
   - `puzzle_payload JSONB NOT NULL DEFAULT '{}'::jsonb`
   - `min_version_code INTEGER NOT NULL DEFAULT 1`
2. **جدول التقدم المختصر `public.puzzle_oasis_progress`:**
   - صف واحد فقط لكل لاعب (حجم `< 1 KB`) يُخزّن أعلى مرحلة مفتوحة في «واحة الألغاز»، سلسلة اللغز اليومي المتقاطع، ونجوم الألغاز — مع مزامنة محلية أولاً (`Local-First`) ورفع تفاضلي عند إكمال المرحلة فقط!
3. **دمج الألغاز داخل حزم `Gzip CDN` (`question-packs`):**
   - تُجمَّع ألغاز «واحة الألغاز» في ملف مضغوط `.json.gz` واحد (`~18 KB` لكل `250` لغزاً!) وتُحفظ محلياً للعمل أوفلاين 100%، فلا تُستهلك استعلامات صفوف SQL الخام!
4. **إضافة علمين سياديين جديدين في `app_release_config.feature_flags`:**
   - `puzzle_oasis` (إظهار/إخفاء «واحة الألغاز» بالكامل عن بُعد).
   - `multi_mode_puzzles` (تفعيل/تعطيل الأنماط التفاعلية الجديدة داخل المراحل والعودة التلقائية لـ `mcq` عند الطوارئ).

---

## 5️⃣ نظام التحديث التلقائي الذكي (`DynamicInAppUpdateService`)

إغلاق نهائي للحاجة لتحديث `latest_version_code` يدوياً بعد موافقة Google Play:
1. عند فتح `HomeScreen` (بعد الإطار الأول وبحد أقصى مرة كل `6` ساعات)، يستدعي التطبيق `InAppUpdate.checkForUpdate()` من `Play Core`.
2. **قاعدة الذكاء المزدوج:**
   - إذا أبلغ Google Play أن `updateAvailability == updateAvailable` و`availableVersionCode > currentBuild`: يعرض التطبيق **نافذة التحديث الاختياري اللطيفة تلقائياً** حتى لو لم يُحدَّث `latest_version_code` في لوحة الإدارة بعد!
   - إذا رفع المدير `latest_version_code` في لوحة الإدارة **قبل** موافقة Google Play، يتحقق التطبيق أولاً من `Play Core`؛ فإذا لم يكن التحديث متاحاً فعلياً على المتجر بعد، يؤجّل النافذة الاختيارية بصمت ولا يُحبط اللاعب!
   - يظل `min_version_code` في لوحة الإدارة صاحب الكلمة السيادية العليا لقرار **التحديث الإلزامي** ورسالة التحديث العربية المخصّصة.

---

## 6️⃣ جدول المعالم وخطوات التنفيذ التفصيلية (`M39` ← `M42`)

| المعلم | النطاق والملفات الأساسية | معيار القبول والتحقق (Gate) |
| :--- | :--- | :--- |
| **`M39` — طبقة البيانات والتطبيع والترحيل السحابي (`028a/b`)** | • `supabase/migrations/028a_multi_mode_puzzles_and_oasis.sql` + `028b` (مطبّقة ومختبرة حياً بـ `SAVEPOINT ROLLBACK` + `export_supabase_schema.py`)<br>• `lib/core/arabic_puzzle_normalizer.dart`<br>• `lib/data/models/question_model.dart` + `lib/data/models/puzzle_payload_models.dart`<br>• `lib/data/services/dynamic_in_app_update_service.dart` + تحديث `app_control_coordinator.dart` | • `0 Overloads`، `0` تسريب `anon`، توافق 100% مع النسخ القديمة<br>• اختبارات وحدة شاملة لـ `ArabicPuzzleNormalizer` (همزات/تشكيل/تاء مربوطة) و`DynamicInAppUpdateService` (`15+` اختباراً) |
| **`M40` — محرّك الواجهات التفاعلية الستة (`lib/ui/widgets/puzzles/`)** | • `word_wheel_canvas.dart` (`CustomPainter` + سحب اللمس + تدرّج النبض)<br>• `mini_crossword_grid.dart` (`5×5` / `6×6` + لوحة حروف مدمجة)<br>• `letter_tiles_rack.dart`<br>• `verse_sequence_builder.dart`<br>• `match_pairs_board.dart`<br>• `true_false_swipe_card.dart`<br>• `puzzle_stage_dispatcher.dart` + `puzzle_hint_bar.dart` | • كل ملف UI `<= 400` سطر<br>• `0 overflow` على `360×800dp RTL` في جميع الثيمات الأربعة<br>• اختبارات ودجات تفاعلية لكل نمط من الأنماط الستة (`18+` اختباراً) |
| **`M41` — «واحة الألغاز والكلمات الإسلامية» + ترقية جميع مراحل خريطة الفتوحات (`Ch1–Ch4` الـ `40` مرحلة) + `QuizScreen`** | • `lib/ui/screens/puzzles/puzzle_oasis_hub_screen.dart`<br>• `lib/ui/screens/puzzles/puzzle_play_screen.dart`<br>• `lib/data/services/puzzle_oasis_service.dart`<br>• `assets/puzzles/oasis_core_pack.json` (`120` لغزاً مدقّقاً شرعياً عبر الأنماط الستة)<br>• ترقية `ConquestBattleScreen` + `ConquestBattleQuestionCard` + `QuizScreen` + `QuizQuestionBody` بـ `PuzzleStageDispatcher` الموحّد<br>• ترقية مراحل الفصول الـ `4` الحالية (`assets/questions/campaign_ch1..ch4.json` — `40` مرحلة) بمزيج تفاعلي من الأنماط الستة (كلمات كراش، حروف مبعثرة، صح/خطأ، وصل أزواج، ترتيب مقاطع، ومتقاطعة `5×5` للزعماء) مع الحفاظ على `100%` من نجوم اللاعبين المحفوظة | • عمل أوفلاين 100% + حفظ محلي فوري + دمج سحابي `GREATEST`<br>• التحقق من عمل الأنماط الستة داخل **كلٍّ من واحة الألغاز وجميع مراحل الخريطة الـ `40`** + مراجعة شرعية 100% وفق منهج أهل السنة والجماعة |
| **`M42` — تطابق `admin_web/` + `cms-content-json-generator` + بوابة إطلاق `v1.5.0+29`** | • دعم إنشاء ومعاينة الألغاز الستة والتحقق الآلي من الشبكات المتقاطعة في `admin_web/js/modules/` (`JS_OVER_350 = 0`) ولوحة الإدارة داخل التطبيق<br>• تحديث مهارة `.agents/skills/cms-content-json-generator/` لدعم قوالب الألغاز الستة<br>• توحيد الإصدار `1.5.0+29` في المواضع الأربعة + بناء وتوقيع `AAB`/`APK` + فحص `classes.dex` وأرشفة `mapping.txt` | • `flutter analyze` = `No issues found!`<br>• `100%` اختبارات ناجحة (`~345+` اختباراً)<br>• حجم تحميل `arm64` يبقى `<= 12.5 MB` |
