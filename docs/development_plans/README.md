# 🗺️ الدليل الشامل وخرائط الطريق التطويرية — مشروع «معركة أحفاد الصحابة»
> **المسار الأساسي:** `docs/development_plans/`  
> **تاريخ التحديث:** 8 ديسمبر 2026  
> **الإصدار الحالي المستقر والمدمج على `main`:** `1.5.1+30` *(مبني ومضغوط ومموّه وموقّع بـ `v1.5.1+30` وجاهز للرفع على Google Play Console فوق الترحيلات الحية `027a`–`027f` + `028a` + `029a` على Supabase، مع نشر `41` وحدة في `admin_web/` حياً على Vercel بـ `26` علماً سيادياً و`privacy-policy` الحية)*  
> **كبير المهندسين ومسؤول المعمارية:** م. محمد لطف  
> **معيار الجودة والهندسة:** معايير التطوير العالمية لبيئات الإنتاج (Clean Architecture Plan 21 — Waves 1–4 + Plan 13 v2 Conquest Map 2.5D + 100% Theme Unification + Plan 15 Audio & Native Haptics + Migration 026 Hierarchical Library CMS + Plan 12+ Viral Cards, Native Widget, Floating Zikr Capsule, Local-TZ Notifications & Daily/Weekly Challenges + Plan 17 Sovereign 26-Flag Control Matrix, Dynamic Ethics Dictionary, Diwan v2, Guild & Mutual Private Chats, Owner Audit Console, Forensic Hardening & GZIP Delta Prefetch + `027d/027e/027f` Private Rooms, Invite Codes, Matchmaking Tier-3 Rescue, Atomic Completion Barrier & Security Hardening + `M38` Android Closed-App Notifications P0 Fix & Floating Zikr Overlay Hardening + Plan 22 (`M39`–`M42` / `028a`) Multi-Mode Puzzle Engine (`6` Interactive Modes), «واحة الألغاز والمعرفة» (`18` Multi-Domain Stages / `60` Puzzles), Dual Play Core Dynamic Auto-Update & Crossword Intersection Bulk Validator + **Plan 23 (`M43`–`M46` / `029a` حي على Supabase) «أطلس الفتوحات والتاريخ الإسلامي الكبير»: شاشة الأطلس القاري 2.5D + توسعة الخريطة من `4` إلى `10` فصول (`100` مرحلة / `300 ★` / `640` تحدياً متعدد الأنماط / `226` لغزاً تفاعلياً / `20` متقاطعة زعماء / `20` مخطوطة / `10` أطر ملكية / `20` لقباً) + المحاكاة الافتراضية للـ GPU (`ListView.builder`)** + `0` Analyzer Issues).

---

## 🏛️ الفلسفة الاستراتيجية للمنظومة

تحويل **«معركة أحفاد الصحابة»** من مجرد تطبيق مسابقات تقليدي إلى **منصة ألعاب إسلامية ملحمية حية ومجتمع تنافسي عالمي** يجمع بين:
1. **منظومة المستويات الـ 100 والميادين التنافسية الستة وسوق الفرسان** (الخطة 08).
2. **التحديات المتقدمة** (إعادة النزال الفوري، الغرف الخاصة بـ PIN، المطابقة بالكؤوس، ومحرك أشباح الصحابة).
3. **القيادة السحابية الموفّرة (`App Control & Hybrid Admin`)** عبر بوابات الصيانة والتحديث، الأحداث الديناميكية، الرسائل الموجّهة، ولوحة الويب `admin_web/`.
4. **بوابة المحتوى والمتجر الديناميكي (`1.0.19+20`)** لتحديث الأسئلة والمكتبة والألقاب والثيمات وإخفاء/إظهار العناصر عن بُعد عبر الكاش التفاضلي (`Delta Cache`) دون استنزاف Supabase (الخطة 09).
5. **منظومة التواصل الاجتماعي والتنافس الجماعي والبريد الملكي (`1.1.0+21`)** بديوان الأحفاد الآمن، الكتائب ومعركة الجمعة، والبطولات الحية حتى 100 مشارك (الخطة 10).
6. **منظومة الرقابة الإدارية المتقدمة وحظر وصلاحيات اللاعبين الفردية (`1.1.0+21`)** داخل التطبيق وعبر لوحة الويب مع التحصين الكامل لـ Android 15/16 Edge-to-Edge (الخطة 11).
7. **المستويات المرنة، الاستيراد الجماعي لملفات JSON، حزم `Gzip CDN`، والتطابق الإداري الكامل من الجوال (`1.2.0+22` ← `1.2.1+23`)** مع الموجة الأولى من إعادة الهيكلة النظيفة (الخطة 20 + الموجة 1 من الخطة 21).

---

## 📑 فهرس خطط التطوير المنجزة والمستقبلية (Master Index)

### 🟢 أولاً: الخطط والموجات المكتملة 100% والمطبّقة حياً (`1.5.1+30`)

| # | اسم الخطة / الإنجاز | الملف التوثيقي | الحالة الحالية | النطاق والترحيل |
| :-: | :--- | :--- | :--- | :--- |
| **👑 08** | **الميثاق المعماري الشامل (100 مستوى + 6 ميادين + سوق الفرسان + 4 ثيمات)** | [`08_ULTIMATE_MASTER_ARCHITECTURE.md`](./08_ULTIMATE_MASTER_ARCHITECTURE.md) | **✅ مكتمل 100%** | الترحيل `009` + المراحل M1..M6 |
| **📂** | **مجلد المراحل التفصيلية لمنظومة المجد (M1 إلى M6)** | [`master_levels_system/README.md`](./master_levels_system/README.md) | **✅ مكتمل 100%** | الإصدارات `1.0.8+9+` |
| **⚔️** | **منظومة التحديات الكبرى (إعادة النزال + الغرف الخاصة + أشباح الصحابة)** | [`multiplayer_matchmaking_system/README.md`](./multiplayer_matchmaking_system/README.md) | **✅ مكتمل 100%** | الترحيلات `010`–`014` (`1.0.18+19`) |
| **🎛️ 09** | **منظومة المحتوى الديناميكي، المتجر السحابي، الإظهار/الإخفاء، والتحصين الأمني** | [`09_DYNAMIC_CMS_AND_ADMIN_SUITE.md`](./09_DYNAMIC_CMS_AND_ADMIN_SUITE.md) | **✅ مكتمل 100%** | الترحيل `016` (`1.0.19+20`) |
| **📬 10** | **صندوق البريد الملكي، كفاءة موارد Supabase، ديوان الأحفاد، الكتائب، والبطولات الحية** | [`10_ROYAL_INBOX_RESOURCES_AND_SOCIAL_ECOSYSTEM.md`](./10_ROYAL_INBOX_RESOURCES_AND_SOCIAL_ECOSYSTEM.md) | **✅ مكتمل 100%** | الترحيلات `017`–`020` (`1.1.0+21`) |
| **🛡️ 11** | **لوحة الإشراف المتقدمة (الديوان والكتائب)، حظر وصلاحيات اللاعبين الفردية، والتحصين الشامل** | [`11_ADMIN_MODERATION_PERMISSIONS_AND_POLISH.md`](./11_ADMIN_MODERATION_PERMISSIONS_AND_POLISH.md) | **✅ مكتمل 100%** | الترحيل `021` (`1.1.0+21`) |
| **🩹 022** | **الإصلاح الجراحي الحي لفلتر أخلاق الديوان (`E'...'` + فصل الجذور القصيرة)** | [`022_hotfix_diwan_profanity_filter.sql`](../../supabase/migrations/022_hotfix_diwan_profanity_filter.sql) | **✅ مطبّق ومختبر حياً (16/16)** | الترحيل `022` |
| **🏗️ 21 (W1)** | **الموجة الأولى من الكود النظيف: تفكيك `app_control_models` و`AdminService` وتصفير `203` تحذير** | [`21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md`](./21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md) | **✅ مدمجة في `main`** | `M23` (`1.2.0+22`) |
| **📦 20** | **المستويات المرنة (`1–100`)، الاستيراد الجماعي لـ `JSON`، حزم `Gzip CDN`، `rotating_pool`، والتطابق الإداري الكامل من الجوال + تصدير CSV** | [`20_BULK_QUESTIONS_CDN_PACKS_DYNAMIC_LEVELS_AND_SCALING.md`](./20_BULK_QUESTIONS_CDN_PACKS_DYNAMIC_LEVELS_AND_SCALING.md) | **✅ مكتمل 100% ومطبّق حياً** | الترحيل `023` (`1.2.0+22` + `1.2.1+23`) |
| **🌐 21 (W2)** | **الموجة الثانية من الكود النظيف: تفكيك `admin_web/` إلى `27` وحدة `Native ES Modules` وتحميل كسول لـ `8` تبويبات + `3` ملفات CSS** | [`21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md`](./21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md) | **✅ مدمجة في `main`** | `Gate 2`: Edge CDP `8/8`، `0` أخطاء (`0fa53f3`) |
| **🧩 21 (W3)** | **الموجة الثالثة + التحصين الجنائي: تفكيك `MultiplayerService` و`OnlineMatchController` وكل الـ `45` ملف UI `> 400` سطر + تصفير التسريبات و`empty_catch`** | [`21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md`](./21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md) | **✅ مدمجة في `main`** | `Gate 3`: `0` UI `> 400`، `0` God Files، `189/189` (`1bbb465`) |
| **🗄️ 21 (W4)** | **الموجة الرابعة والأخيرة (إتمام الخطة 21 بنسبة 100%): المولد الحتمي `tools/export_supabase_schema.py` + `supabase/schema/` (`8` ملفات + `FUNCTIONS_INDEX.md`) + `functions/_shared/cors_and_auth.ts` (باستثناء `privacy-policy`)** | [`21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md`](./21_CLEAN_ARCHITECTURE_REFACTORING_MASTER_PLAN.md) | **✅ مدمجة في `main`** | `Gate 4`: `29` جدولاً، `34` سياسة RLS، `40` فهرساً، `9` مشغّلات، `98` دالة، `0` Overloads |
| **🗺️ 13 v2** | **خريطة الفتوحات التفاعلية الكبرى «طاولة القائد 2.5D» (`4` فصول • `40` مرحلة • `256` سؤالاً • `3` شيدرز • قارئ المخطوطات • تخطيط الهرم `1+2` • توحيد الثيمات `40/40` شاشة + إغلاق الثغرات الـ `12`)** | [`13_CONQUEST_MAP_AND_STORY_MODE.md`](./13_CONQUEST_MAP_AND_STORY_MODE.md) | **✅ مكتمل 100% ومطبّق حياً** | الترحيلان `025a/025b` (`1.3.0+24`) |
| **🎵 15** | **الصوتيات المهيبة (`100%` خالية من المعازف) + محرك النبض الحسي الأصلي (`HapticService` + `MainActivity.kt` `VibratorManager`/`VibrationEffect`) + تحصين المودالات المعتمة `100%`** | [`15_VOCAL_ACOUSTICS_AND_HAPTICS.md`](./15_VOCAL_ACOUSTICS_AND_HAPTICS.md) | **✅ مكتمل 100% ومُدمج** | `M30` (`1.3.0+24`) |
| **📖 026** | **منظومة المكتبة الإسلامية الديناميكية والرفع الهرمي `JSON` (`sub_sections`) + متصفح الإدارة الجماعية + التصفح بـ `3` مستويات وشريط «السابق/التالي» + مهارة `cms-content-json-generator` الدائمة** | [`026_library_bulk_cms.sql`](../../supabase/migrations/026_library_bulk_cms.sql) | **✅ مكتمل 100% ومطبّق حياً** | الترحيل `026` + `M31` (`1.3.0+24`) |
| **🚀 12+** | **محرّك النمو الفيروسي (بطاقات `7` مواضع + ودجت أندرويد «مخطوطة اليوم» + روابط `sahaba://`) + الكبسولة العائمة للأذكار ومقولات السلف (`Android 8–16` + داخل التطبيق) + الإشعارات بالتوقيت المحلي + طور «تحدي اليوم الموحّد ومهام الأسبوع» + ضغط وتقليص حزمة المتجر (`47.02 MB` AAB / `~11.93 MB` تحميل)** | [`12_VIRAL_CARDS_AND_ANDROID_WIDGETS.md`](./12_VIRAL_CARDS_AND_ANDROID_WIDGETS.md) | **✅ مكتمل 100% ومُدمج في `main`** | `M32` + `M33` (`1.3.1+25` — `0` SQL) |
| **👑 17** | **منظومة التحكم السيادي (`24` علماً + مصفوفة فردية ثلاثية + `bypass_maintenance`) + موسوعة الأخلاق الديناميكية ومختبر الجمل + الديوان `v2` + دردشة الكتيبة + الصداقات والمحادثات الخاصة (`14d/30d TTL`, `0` اتصالات خاملة) + مركز رقابة المالك الحصري بالويب والتطبيق + التحصين الجنائي و`PopScope` وحزم `GZIP Delta Prefetch`** | [`17_DYNAMIC_ETHICS_FILTER_AND_SOCIAL_CHAT_V2.md`](./17_DYNAMIC_ETHICS_FILTER_AND_SOCIAL_CHAT_V2.md) | **✅ مكتمل 100% ومطبّق حياً** | الترحيلات `027a/027b/027c` + `M34/M35` (`1.4.0+26`) |
| **⚔️ 027d/e/f** | **تحصين الغرف الخاصة وأكواد الدعوة والساحة الحية + إنقاذ المطابقة الأونلاين المتتالية (`3 Tiers` + حارس `3m/'cancelled'`) + حاجز نهاية المباراة الذري (`FOR UPDATE` + حارس `20s` + واجهة الانتظار + الانسحاب الفوري + الشبح `0s` + إكمال البوت العادل + إعادة النزال الذرية وتوريث الودّية) + التحصين الأمني `027f` (`anon 29 -> 12`)** | [`027f_security_hardening_anon_and_ghost_cleanup.sql`](../../supabase/migrations/027f_security_hardening_anon_and_ghost_cleanup.sql) | **✅ مكتمل 100% ومطبّق حياً** | الترحيلات `027d/027e/027f` + `M36/M37` (`1.4.1+27`) |
| **🔔 M38** | **الإصلاح العاجل لإشعارات الأذكار المغلقة (`drawable/ic_stat_notification` + `res/raw/keep.xml` + قواعد `Gson TypeToken` لـ R8 Full Mode + التعافي الذاتي `v5` ومنع سباق `SplashScreen` + زر التجربة) + تحصين الكبسولة العائمة لأندرويد `8–16` (`WindowContext`، سقف `ANR 8.2s`، إعادة محاولة `12m` عند قفل الشاشة، `QUICKBOOT_POWERON`، `ensureArmed`)** | [`V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md`](../reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md) | **✅ مكتمل 100% ومُدمج** | `M38` (`1.4.2+28` — `0` SQL) |
| **🧩 22** | **محرّك الألغاز التفاعلية (`6` أنماط: عجلة الحروف بشريط معاينة حي وتتبع `nodeIndex`، المتقاطعة `5×5` RTL، بلاطات الحروف، ترتيب المقاطع، وصل الأزواج، صح أم خطأ) + ترقية `40/40` مرحلة في الخريطة (`88` لغزاً + `8` متقاطعات زعماء) + «واحة الألغاز والمعرفة» (`18` مرحلة شاملة المجالات / `60` لغزاً) + التحديث التلقائي المزدوج `Play Core` + تكافؤ `26` علماً ومدقّق تقاطعات المتقاطعة** | [`22_MULTI_MODE_PUZZLE_ENGINE_AND_ISLAMIC_WORD_OASIS.md`](./22_MULTI_MODE_PUZZLE_ENGINE_AND_ISLAMIC_WORD_OASIS.md) | **✅ مكتمل 100% ومطبّق حياً** | الترحيل `028a` + `M39`–`M42` (`1.5.0+29`) |
| **🗺️ 23** | **«أطلس الفتوحات والتاريخ الإسلامي الكبير» (شاشة الأطلس القاري 2.5D `GrandIslamicAtlasScreen` بخرائط الإدريسي الشعاعية + توسعة الخريطة من `4` إلى `10` فصول / `100` مرحلة / `300 ★` / `640` تحدياً متعدد الأنماط / `226` لغزاً تفاعلياً / `20` متقاطعة زعماء / `20` مخطوطة + `18` مكافأة شرفية في `029a` + `6` أطر ملكية إجرائية + محاكاة GPU `ListView.builder` + حزم أوفلاين فورية `< 1.5 MB` مع ربط `Gzip CDN`)** | [`23_GRAND_ISLAMIC_ATLAS_CONQUEST_EXPANSION_CH5_TO_CH10.md`](./23_GRAND_ISLAMIC_ATLAS_CONQUEST_EXPANSION_CH5_TO_CH10.md) | **✅ مكتمل 100% ومطبّق حياً** | الترحيل `029a` + `M43`–`M46` (`1.5.1+30`) |

*(ملاحظة معمارية: تم استيعاب وتطوير المسودات السابقة للخطة 03 «ديوان الأحفاد» والخطة 07 «الكتائب والبطولات» بالكامل وتطبيقهما حياً ضمن الخطتين المكتملتين 10 و 11).*

---

### 🚀 ثانياً: خارطة طريق التطوير المستقبلية الكاملة والمعالم الموحّدة (`M47` ← `M53`)

> **مسار التطوير المعتمد بعد إطلاق `v1.5.1+30` (الخطة `23`):** ينطلق إلى **الأقسام المعرفية الستة الجديدة وأتمتة المتجر (`24`)** إلى جانب الخطط الاستراتيجية (`19`, `18`, `14`, `16`) — مع التزام كامل بالتوافق الخلفي (`100% Additive-Only`) وخفة الحجم ومعايير `AGENTS.md`.

| # | اسم الخطة التطويرية المستهدفة | الملف التوثيقي | الإصدار والمعالم | الترحيل القادم | الأولوية |
| :-: | :--- | :--- | :---: | :---: | :---: |
| **📚 24** | **الأقسام المعرفية الستة الجديدة (`600+` سؤال ولغز: الصحابة، الأنبياء، غريب القرآن، العلماء، المعالم، وركن الأشبال مع وضع الحماية العائلية) + `CategoriesScreen v2` + استوديو الألغاز في `admin_web/` + أتمتة الرفع لـ Google Play (`API v3 / MCP`)** | [`24_NEW_KNOWLEDGE_DOMAINS_AND_PLAY_CONSOLE_AUTOMATION.md`](./24_NEW_KNOWLEDGE_DOMAINS_AND_PLAY_CONSOLE_AUTOMATION.md) | **`v1.5.2+31`**<br>(`M47`–`M49`) | `030` | 🔥 فورية (الأعلى أثراً) |
| **💰 19** | **منظومة الدخل الحلال المستدام، اشتراكات «الفارس الملكي VIP»، زر الدعم، وتوافق Google Play Billing + Redeem Codes** | [`19_MONETIZATION_VIP_SUBSCRIPTIONS_AND_GOOGLE_PLAY_COMPLIANCE.md`](./19_MONETIZATION_VIP_SUBSCRIPTIONS_AND_GOOGLE_PLAY_COMPLIANCE.md) | **`v1.6.0+32`**<br>(`M50`) | `031` | 🔥 سيادية |
| **⚔️ 18** | **حوكمة الكتائب المتقدمة، صلاحيات القائد والنائب، محرك الاستقطاب والدعوات، والبطولات الداخلية** | [`18_GUILDS_GOVERNANCE_AND_RECRUITMENT_SYSTEM.md`](./18_GUILDS_GOVERNANCE_AND_RECRUITMENT_SYSTEM.md) | **`v1.6.1+33`**<br>(`M51`) | `032` | 🟠 استراتيجية |
| **🏆 14** | **المواسم الهجرية التنافسية وخوارزمية التصفير الناعم وقاعة الشرف التذكارية** | [`14_SEASONS_AND_HALL_OF_FAME.md`](./14_SEASONS_AND_HALL_OF_FAME.md) | **`v1.6.2+34`**<br>(`M52`) | `033` | 🟠 استراتيجية |
| **📖 16** | **خزانة السيرة التفاعلية وتوسعة محرك «المعلم الحكيم» لمراجعة الأخطاء الذاتية** | [`16_SPACED_REPETITION_AND_LORE_VAULT.md`](./16_SPACED_REPETITION_AND_LORE_VAULT.md) | **`v1.6.3+35`**<br>(`M53`) | — | 🟢 تعليمية |

```mermaid
flowchart LR
    V142["✅ v1.4.2+28 (حي على المتجر)"] --> P22["🧩 الخطة 22 • v1.5.0+29 (M39–M42)\nمحرك الأنماط الـ 6 + واحة الألغاز + تحديث تلقائي"]
    P22 --> P23["🗺️ الخطة 23 • v1.5.1+30 (M43–M46)\nأطلس الفتوحات الكبير: 10 فصول / 100 مرحلة"]
    P23 --> P24["📚 الخطة 24 • v1.5.2+31 (M47–M49)\nالأقسام الـ 6 + ركن الأشبال + أتمتة Play API"]
    P24 --> P19["💰 الخطة 19 • v1.6.0+32 (M50)\nVIP والدخل الحلال"]
    P19 --> P18["⚔️ 18 + 🏆 14 + 📖 16\nحوكمة الكتائب والمواسم وخزانة السيرة"]
```

---

## ⚠️ سجل الأخطاء والملاحظات الهندسية الحرجة وضوابط الإطلاق (Critical Audit Notes)

1. **فلتر الأخلاق الديناميكي والموسوعة السحابية (`022` + `027a/027b`):** ✅ **تم إغلاق الحجب الخاطئ (`022`) وترقيته إلى موسوعة أخلاق ديناميكية وقائمة بيضاء ومختبر جمل حي في `1.4.0+26` (`027a/027b`)**.
2. **ضوابط Google Play Console والإطلاق الرسمي:**
   - تمت الموافقة على الإنتاج وأصبحت `1.1.0+21` حية على المتجر؛ أي تعديل سحابي لاحق يلتزم بـ `100% Additive-Only` لحماية اللاعبين على النسخ السابقة.
   - إكمال إقرار **`Declare your trader status`** في Play Console والتسجيل في **`15% Service Fee Tier`**.
   - **ممنوع وضع أرقام حسابات بنكية أو محافظ محلية (مثل الكريمي/جيب) داخل نسخة متجر Google Play حتى كنص بدون رابط**؛ يُعتمد `Google Play Billing` + أكواد القسائم (`Redeem Codes`) داخل التطبيق (تفاصيل كاملة في **الخطة 19**).
3. **مرجع اتصالات وأمان Supabase (`khatzzpqxaiwuoodgcst`):**
   - التطبيق و`admin_web/` يستخدمان `Project URL` + `anon key` فقط؛ و**يُمنع منعاً باتاً** وضع `DIRECT_URL (:5432)` أو `DATABASE_URL (:6543)` داخل كود العميل.
   - عملاء `1.2.0+22` و`1.2.1+23` يستخدمون `get_cms_bundle_v2` وحزم `Gzip CDN` (`question-packs`) مما يلغي سحب صفوف `quiz_questions` الخام للأقسام المضغوطة (`~21.4 KB` لكل `1,000` سؤال).

---

## 🛡️ بوابات الجودة الصارمة (Quality Gates)

قبل دمج أي سطر برمجي من الخطط المستقبلية إلى الفرع الرئيسي (`main`):
1. **دستور الوكيل (`AGENTS.md` / `AGENT.md`):** عدم استخدام أي كود صوري أو مؤقتات غير مربوطة، والتطبيق الحي على Supabase مع التحقق البرمجي قبل التسليم.
2. **فحص المترجم والاختبارات:** اجتياز `flutter analyze lib test` (**`No issues found!`**) وكافة الاختبارات التلقائية بنسبة 100%.
3. **أمان البيانات السحابية:** كتابة سياسات `RLS` صارمة و`auth.uid()` واستخدام `#variable_conflict use_column` و`SET search_path = public, auth` و`REVOKE ALL ... FROM PUBLIC, anon` في الدوال الإدارية.
4. **الحفاظ على خفة الحجم وتوفير الباقة:** اعتماد حزم `Gzip CDN` و`Delta Cache` (`cache_schema_version = 2`) لحماية موارد Supabase المجانية.
5. **توثيق التحديثات:** التحديث الفوري لكلٍّ من `PROJECT_STATUS.md` و`docs/development_plans/README.md` عقب إنجاز أي خطة أو إصدار.
