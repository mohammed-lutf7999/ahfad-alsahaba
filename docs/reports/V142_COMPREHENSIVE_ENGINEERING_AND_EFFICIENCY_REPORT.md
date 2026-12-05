# 🏆 التقرير الهندسي والتدقيقي الشامل — منظومة «معركة أحفاد الصحابة» (`v1.4.2+28`)

> **تاريخ الإصدار والتدقيق:** 5 ديسمبر 2026  
> **الإصدار الرسمي المبني والموقّع:** `1.4.2` (`versionCode = 28` • `com.ahfad.alsahaba.battle`)  
> **الفرع والوسم على GitHub:** `main` • الكوميت المصدري للنسخة `065be4a` • الوسم `v1.4.2+28`  
> **مشروع Supabase الحي:** `khatzzpqxaiwuoodgcst` (`35` ترحيلاً حياً من `001` حتى `027f` • `latest_version_code = 25` محفوظاً حتى اعتماد المتجر)  
> **لوحة الويب الحية:** `https://ahfad-alsahaba-adminweb.vercel.app` (`41` وحدة ES Modules • `HTTP 200`)  
> **سياسة الخصوصية الحية:** `https://khatzzpqxaiwuoodgcst.supabase.co/functions/v1/privacy-policy` (`HTTP 200`)  
> **كبير المهندسين والمسؤول:** م. محمد لطف  

---

## 1️⃣ التحقق من اكتمال التوثيق داخل المستودع (Documentation Completeness Audit)

| الملف التوثيقي | الحالة | التغطية الفعلية |
| :--- | :---: | :--- |
| [`PROJECT_STATUS.md`](../../PROJECT_STATUS.md) | ✅ محدّث 100% | الترويسة، السجل التراكمي (`#1` ← `#58`)، سجل الإصدارات التاريخي (`1.0.4+5` ← `1.4.2+28`)، والهوية التقنية الكاملة مع بصمات `SHA-256` وأحجام `AAB`/`APK` |
| [`docs/development_plans/README.md`](../development_plans/README.md) | ✅ محدّث 100% | فهرس جميع الخطط المنجزة حتى `027d/e/f` و`M38` (`1.4.2+28`) وخارطة الطريق المتبقية (`19` ← `1.5.0+29`, `18`, `14`, `16`) |
| [`README.md`](../../README.md) | ✅ محدّث 100% | تمت مزامنته من `1.1.0+21` إلى `1.4.2+28` (`305/305` اختباراً، `35` ترحيلاً، `24` علماً سيادياً، `41` وحدة JS) وإصلاح تكرار مقطع أوامر البناء |
| [`AGENTS.md`](../../AGENTS.md) و[`AGENT.md`](../../AGENT.md) | ✅ محدّث 100% | دستور التنفيذ الهندسي الصارم شاملاً البند الإلزامي #5 لأرشفة `mapping.txt` ورموز Dart في `build/debug-info/` و`.release_archives/` |
| [`supabase/schema/`](../../supabase/schema/FUNCTIONS_INDEX.md) | ✅ محدّث 100% | مرآة حتمية (`8` ملفات مجال + `FUNCTIONS_INDEX.md`) لـ `35` ترحيلاً (`37` جدولاً، `43` سياسة RLS، `61` فهرساً، `9` مشغّلات، `139` دالة، `0 Overloads`) |
| [`docs/reports/V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md`](./V142_COMPREHENSIVE_ENGINEERING_AND_EFFICIENCY_REPORT.md) | ✅ دائم بالمستودع | هذا التقرير المرجعي المفصّل لحزم البناء والإصلاحات وتقييم الكفاءة والدقة والسرعة والتوفير والأمان |
| `PROJECT_STATUS_REPORT.pdf` و`التقرير_الهندسي_الشامل...pdf` | ℹ️ أرشيف `1.1.0+21` | مُعلَّمان صراحةً في ترويسة `PROJECT_STATUS.md` كأرشيف تاريخي لنسخة `2026-11-20` (لا يوجد سكربت توليد PDF داخل المستودع) |

---

## 2️⃣ السجل المفصّل لجميع ما تم بناؤه وإصلاحه (من `v1.3.0+24` حتى `v1.4.2+28`)

### أ. الإصدار `1.4.2+28` (`M38` — `0` تعديلات SQL): الإصلاح الجذري لإشعارات الأذكار المغلقة وتحصين الكبسولة العائمة
| المعرّف | الخطورة | العطل الجذري المكتشف | الحل الهندسي المنفّذ والإثبات المادي |
| :--- | :---: | :--- | :--- |
| **M38-01** | 🔥 **P0 حرج** | تمرير `'launcher_icon'` إلى `flutter_local_notifications` بينما يبحث المحرك داخل `res/drawable/` حصراً، ولم يكن يوجد `drawable/launcher_icon` ← فشل صامت بنسبة **100%** لتهيئة وجدولة الإشعارات (`PlatformException: invalid_icon`) مع ابتلاع الخطأ في `catch`. | إنشاء أيقونة هلال ونجمة أحادية اللون متوافقة مع Android 7–16 في `android/app/src/main/res/drawable/ic_stat_notification.xml` وحمايتها من حذف R8 عبر `android/app/src/main/res/raw/keep.xml` (`tools:keep`)، وتوحيد `NotificationService.androidSmallIcon = 'ic_stat_notification'`؛ **إثبات `aapt2`:** `resource 0x7f07007c drawable/ic_stat_notification` في الـ APK و`base/res/drawable/ic_stat_notification.xml` (`1,020` B) في الـ AAB. |
| **M38-02** | 🔥 **P0 حرج (Release-Only)** | كشف الفحص الثنائي لـ `classes.dex` أن **R8 Full Mode** مسح التوقيع الجينيري `<NotificationDetails>` من `ScheduledNotificationReceiver$1` و`<ArrayList<NotificationDetails>>` من `FlutterLocalNotificationsPlugin$1` (تقلّصا إلى `Lcom/google/gson/reflect/a;`) ← كان سينهار في الـ Release بـ `RuntimeException: Missing type parameter` عند جدولة أو تشغيل أي إشعار موقوت والتطبيق مغلق (رغم نجاح زر التجربة الفوري!). | إضافة قواعد الاحتفاظ الإلزامية بـ `Gson` لـ R8 Full Mode في `android/app/proguard-rules.pro` (`TypeToken`, `* extends TypeToken`, `TypeAdapter`, `TypeAdapterFactory`, `JsonSerializer`, `JsonDeserializer`, `@SerializedName`)؛ **إثبات ثنائي مباشر من `classes.dex` في الـ AAB والـ APK:** استعادة `SIGNATURE = Lcom/google/gson/reflect/TypeToken<Lcom/dexterous/flutterlocalnotifications/models/NotificationDetails;>;` و`TypeToken<ArrayList<NotificationDetails>>` بنسبة **100%**. |
| **M38-03** | 🔴 **P1 عالٍ** | سباق فتح الإشعار عند الإقلاع البارد (`App Closed -> Tap Notification`) مع `SplashScreen` مما قد يدفع شاشة الوجهة فوق `SplashScreen` أو يُضيّعها. | إضافة `deferUntilReady: true` في `main.dart` وحارس `_isNavigationReady` مع استدعاء `NotificationService.markNavigationReady()` فور استقرار `HomeScreen` (محقّق باختبار ودجات في `m38`). |
| **M38-04** | 🟠 **P2 متوسط** | وسم الإشعارات كمجدولة حتى لو فشلت، عدم فحص `pendingNotificationRequests()` أو تغيّر المنطقة الزمنية، وعدم وجود زر لاختبار الإشعار أو إعادة فحص عند `resumed`. | ترقية مفتاح الجدولة إلى `daily_notifications_scheduled_v5`، إرجاع `Future<bool>` حقيقي (`5/5` فقط)، فحص `pendingNotificationRequests()` و`notifications_tz_offset_min` عند الإقلاع و`AppLifecycleState.resumed`، حارس `_isInitialized` في `showInboxAlertNotification`، تحذير `SnackBar` عند نقص الإذن، وزر **`تجربة إشعار الأذكار الآن 🔔`** في `FloatingZikrSettingsSheet`. |
| **M38-05** | 🟠 **P2 متوسط** | 5 ثغرات تشغيلية في الكبسولة العائمة والتطبيق مغلق: استخدام `applicationContext` على Android 11–16 بلا `WindowContext`، غياب سقف أمان لـ `goAsync()` (`<10s ANR`)، إهدار دورة `60–180` دقيقة عند قفل الشاشة، غياب `QUICKBOOT_POWERON` و`ensureArmed` وإلغاء `PendingIntent.cancel()`، وإعادة التفعيل التلقائي غير المرغوب عند العودة للإعدادات. | ترقية `FloatingZikrConfig.kt`, `FloatingZikrOverlayController.kt`, `FloatingZikrReceiver.kt`, `MainActivity.kt`, `AndroidManifest.xml`, `FloatingZikrService`, `FloatingZikrSettingsSheet`: إضافة `DisplayManager + createDisplayContext + createWindowContext(TYPE_APPLICATION_OVERLAY)` لـ API 30+، سقف أمان `SAFETY_FINISH_MS = 8200ms`، إعادة محاولة خفيفة بعد `12` دقيقة عند قفل الشاشة، `QUICKBOOT_POWERON` لكلا المستقبِلين، تحقق مزدوج `hasPendingAlarm` (`FLAG_NO_CREATE` + `nextTriggerAt`) وإلغاء `PendingIntent.cancel()` في `cancelAll()`، قناة `ensureArmed` تحترم العلم السيادي `floating_zikr_capsule`، وحارس `_awaitingOverlayPermissionReturn`. |

### ب. التحصين الأمني السحابي `027f` (`b32e436` — مطبّق ومختبر حياً بلا إعادة بناء)
1. **تقليص سطح `anon` بنسبة `-58.6%`:** سحب `17` صلاحية `EXECUTE` غير مستخدمة عن `anon` (`13` دالة محصورة بالمسجّلين + `4` مشغّلات `trg_fn_*` سُحبت أيضاً من `authenticated`) ← هبوط تحذيرات `anon` في `get_advisors` من **`29` ← `12`** مع الحفاظ المتعمّد والمدروس على `check_is_admin()` متاحة لـ `anon` لأن `5` سياسات `{public}` تستدعيها (تم إثبات قراءة الضيف `SET LOCAL ROLE anon` على الجداول الـ `5` بـ `0` أخطاء `42501`!) وحصر `"Admins read library tombstones"` بـ `TO authenticated`.
2. **تحصين `confirm_ready` الذري وتوحيد تنظيف الأشباح:** إضافة حارس هوية صارم يرفض `auth.uid() IS NULL` لغير `service_role/postgres`، وقفل `FOR UPDATE` في `confirm_ready` مع رفض `'cancelled'` وإرجاع `'finished'` بدقة، وتوحيد تنظيف `find_or_create_ghost_match` على مهلة **`3 minutes`** وحالة **`'cancelled'`**؛ اجتياز **`7/7` اختبارات معاملات حية** (`SAVEPOINT ROLLBACK` + `0` صفوف متبقية).

### ج. أرشفة `mapping.txt` وحماية الرموز من `flutter clean` (`7acf951` + `v1.4.2+28`)
- أرشفة `mapping.txt` ورموز Dart (`arm` / `arm64` / `x64`) في مسارين متطابقين (`build/debug-info/vX.Y.Z+BUILD/` و`.release_archives/vX.Y.Z+BUILD/` المحمي خارج `build/` والمستبعد في `.gitignore`) لكلا الإصدارين `v1.4.1+27` و`v1.4.2+28` مع توثيق بصمة `SHA-256` وإلزام القاعدة في `AGENTS.md` و`AGENT.md`.

### د. الإصدار `1.4.1+27` (`027d/027e` + `M36/M37`): الغرف الخاصة، إنقاذ المطابقة الأونلاين، وحاجز نهاية المباراة الذري
1. **الغرف الخاصة وأكواد الدعوة والساحة الحية (`027d` + `M36`):** توسيع `matches_status_check` لتقبل `'cancelled'` (إغلاق `ERROR 23514` في `cancel_private_room`)، بناء `InviteCodeNormalizer` (تطبيع الأرقام العربية `٠-٩` والفارسية `۰-۹` في العميل والسيرفر)، فرض `TextDirection.ltr` على عرض وإدخال الأكواد، إضافة `2s Polling` احتياطي في `PrivateRoomLobbyScreen`، و`httpSend` fallback في البطولات الحية.
2. **إنقاذ المطابقة الأونلاين المتتالية (`027e` + `M37`):** سياسات RLS الأربع لـ `matchmaking_queue` + `cancel_matchmaking(uuid)` + سلّم `3 Tiers` (`0–4s` كؤوس ← `>=4s` توسيع ← `>=5s` السماح بإعادة التحدي مع تحول ذكي للودي بعد `3` مصنّفة/15د) + إعادة البحث كل `3s` + صلاحية `60s` لـ `lastOpponentId` وعزل الغرف الخاصة.
3. **حاجز نهاية المباراة الذري (`FOR UPDATE`):** منع «الفائزَين المتناقضَين» عبر `mark_player_finished(FOR UPDATE)` و`finish_match(FOR UPDATE)` وحارس سيرفر `20s` (`WAITING_OPPONENT`) وتجميد `submit_answer` و`forfeited` وحراسة `rewards_settled` + واجهة `OnlineMatchWaitingOverlay` + الانسحاب الفوري + حسم الشبح `0s` + إكمال البوت العادل + فهرس `idx_matches_unique_parent_rematch` وتوريث `is_friendly`.

### هـ. الإصدار `1.4.0+26` (`Plan 17` + `027a/027b/027c` + الكوميت 5 الجنائي)
- التحكم السيادي بـ **`24` علماً** + المصفوفة الفردية ثلاثية الحالة (`وراثة / منح / منع`) + `bypass_maintenance` + موسوعة الأخلاق الديناميكية بقائمة بيضاء ومختبر جمل حي + الديوان `v2` (ردود، تفاعلات، إعلان مثبّت) + دردشة الكتائب + الصداقات والمحادثات الخاصة (`14d/30d TTL`، `0` اتصالات خاملة) + مركز رقابة المالك الحصري في الويب (`41` وحدة على Vercel) والتطبيق + `PopScope` في `HomeScreen` + إصلاح تنبيه المحاولة الأخيرة في `QuizScreen` + حزم `GZIP Delta Prefetch` + تحديث `privacy-policy` الحية.

### و. الأساسات السابقة المدمجة (`1.3.0+24` و`1.3.1+25` و`Plan 21`)
- إتمام **الخطة `21` (`Waves 1–4`)** بنسبة 100% (`0` God Files، `UI_OVER_400 = 0`، `JS_OVER_350 = 0`، `supabase/schema/` الحتمي).
- **خريطة الفتوحات 2.5D (`025a/025b`)** + توحيد الثيمات `40/40` شاشة + **الصوتيات الخالية من المعازف والنبض الحسي `HapticService` (`Plan 15`)** + **المكتبة الهرمية الديناميكية `026`** + **البطاقات الفيروسية، ودجت أندرويد «مخطوطة اليوم»، طور تحدي اليوم ومهام الأسبوع (`Plan 12+`)**.

---

## 3️⃣ المراجعة الهندسية المعمّقة: الكفاءة • الدقة • السرعة • التوفير • الأمان • الامتثال

### 1. ⚡ السرعة وزمن الاستجابة (Speed & Latency — أرقام مقاسة من `startup_performance_benchmark_test.dart`)
| المقياس | القيمة المقاسة فعلياً | التقييم الهندسي |
| :--- | :---: | :--- |
| **إقلاع `SplashScreen` (Local-First SWR)** | **`0 ms` تأخير مصطنع** (انتقال `Splash -> Home` ~`871 ms` في بيئة الاختبار) | ✅ ممتاز — يقرأ `SharedPreferences` و`ProfileService` و`AppControl/CMS Cache` محلياً بلا انتظار شبكة |
| **تهيئة `ProfileService.init()` وقاعدة التوقيت** | **`12.7 ms`** للملفات • **`10.6 ms`** لـ `timezone/latest_10y.dart` *(أسرع `4.8×` من `latest.dart`!)* | ✅ ممتاز — تهيئة الإشعارات والـ `ensureArmed` مؤجلة لما بعد الإطار الأول (`addPostFrameCallback`) |
| **بناء ورسم الشاشة الرئيسية (`HomeScreen`)** | **`213 ms`** إطار أول + `0` تمرير عمودي (`Zero-Scroll`) | ✅ ممتاز — تجميع `5` مستمعات في `Listenable.merge` وعزل `RepaintBoundary` |
| **فك ضغط الشعار (`logo.png`) بالذاكرة** | **`256 KB` RGBA** (`cacheWidth=256` خلال `19 ms`) بدلاً من `4.45 MB` (**وفر ذاكرة `94.4%`**) | ✅ ممتاز للأجهزة الاقتصادية (`2–3 GB RAM`) |
| **استجابة الأجهزة الاقتصادية (`Low-End GPU`)** | خفض `BackdropFilter` من `sigma=14` ← `8` وإلغاؤه تماماً عند `MediaQuery.disableAnimationsOf` + إيقاف اهتزاز الكأس عند `0` إشعارات | ✅ ممتاز — يحمي معدل الإطارات والبطارية |
| **استجابة الأونلاين والغرف الخاصة** | مطابقة مفهرسة `<20 ms` على السيرفر + إنقاذ متتالٍ `3s` + `2s Polling` احتياطي للغرف + `1.5s Polling` لحاجز نهاية المباراة + انتقال فوري `0 ms` لزر الإلغاء/البوت | ✅ ممتاز — صفر تجمّد للشبكة |

### 2. 🎯 الدقة والنزاهة البرمجية (Accuracy & Correctness)
| المعيار | القياس الفعلي | التقييم |
| :--- | :---: | :--- |
| **التحليل الساكن (`flutter analyze --no-pub lib test`)** | **`No issues found!`** (`0 errors, 0 warnings, 0 infos`) | ✅ **100%** |
| **الاختبارات الآلية (`flutter test --no-pub -j 4`)** | **`305/305` (`100%`)** عبر **`42` ملف اختبار** (`m3`–`m38` + `edge-to-edge` + `progression` + `benchmarks`) • `0` مؤقتات متسربة | ✅ **100%** |
| **تناسق البنية وحدود الأسطر** | `338` ملفاً في `lib/` (`85,497` سطراً) • **`GOD_FILES = 0`** • **`UI_OVER_400 = 0`** *(أطول ملف UI: `399` سطراً)* • **`JS_OVER_350 = 0`** (`41/41` وحدة ESM بـ `0` أخطاء) | ✅ **100%** |
| **دقة حسم المباريات (`027e/027f`)** | أقفال ذرية `FOR UPDATE` في `confirm_ready`, `mark_player_finished`, `finish_match`, `create_instant_rematch` + فهرس فريد + `0 Overloads` في `139` دالة | ✅ **100%** — استحالة تضارب الفائزين أو تكرار المكافآت |
| **دقة الإشعارات والتطبيق مغلق (`M38`)** | إثبات ثنائي في `classes.dex` (`TypeToken<NotificationDetails>` + `TypeToken<ArrayList<NotificationDetails>>`) + إثبات `aapt2` (`0x7f07007c drawable/ic_stat_notification`) + حارس `markNavigationReady()` | ✅ **100%** — صفر ثغرات Release-Only |

### 3. 💾 التوفير في الحجم، البطارية، وباقة Supabase المجانية (Efficiency & Savings)
| المحور | القياس الفعلي | حجم التوفير المحقق |
| :--- | :--- | :--- |
| **حزمة المتجر (`app-release.aab`)** | **`47.32 MB`** (`49,619,166` B) — **حجم التنزيل الفعلي لـ `arm64-v8a` من Google Play: `~12.03 MB` فقط!** | وفر **`-2.14 MB`+`** مقابل `1.3.0+24` (`49.16 MB`) رغم إضافة خطط `12+` و`17` و`M36–M38`! |
| **حزمة التجربة (`app-release.apk arm64`)** | **`23.24 MB`** (`24,371,989` B) | تشمل `libflutter.so` (`5.07 MB` مضغوط) + `libapp.so` مموّه (`3.23 MB` مضغوط، وفر `~1.19 MB`) + `dex` (`1.68 MB`) + `assets` (`1.59 MB`) |
| **تشذيب الأيقونات واللغات والأصول** | `MaterialIcons-Regular.otf`: **`1,645 KB` ← `42.5 KB`** (`25.3 KB` مضغوط، **`-97.4%`**) • `resources.pb`: **`35.0 KB`** مضغوط (`ar`/`en` فقط، **`-70%`**) • الصوتيات MP3 `96 kb/s` والشعار (`-4.22 MB`) | ✅ ضغط فائق دون أي فقد في الجودة البصرية أو الصوتية |
| **توفير حصة Supabase (`Egress` و`Realtime`)** | 1) حزم أسئلة `Gzip CDN` (`.json.gz` محلياً، `~21.4 KB` لكل `1,000` سؤال = **توفير `~98%`** مقارنة بسحب صفوف SQL الخام) مع `Delta Prefetch` متسلسل بلا حجز RAM.<br>2) `Delta Cache` لـ `CMS` و`Ethics` (طلب عند تغيّر النسخة فقط).<br>3) **`0` اتصالات Realtime خاملة** في الشاشة الرئيسية أو الصداقات (الفتح حصراً داخل الدردشة النشطة والمباراة، والبث الإداري عبر `REST httpSend`، وحذف آلي للخاص بعد `14` يوماً وتقنين التنظيف كل `6` ساعات). | ✅ مصمّم للصمود على الباقة المجانية لآلاف المستخدمين يومياً |
| **البطارية والعمليات الخلفية (`Zero-FGS`)** | الكبسولة العائمة والإشعارات تعمل عبر `AlarmManager.setAndAllowWhileIdle` الخفيف **بلا أي `ForegroundService`** وبلا إيقاظ لمحرك Flutter عند عرض الكبسولة أو تحديث الودجت، مع إعادة محاولة خفيفة عند قفل الشاشة وسقف `8.2s` ضد `ANR`. | ✅ استهلاك بطارية شبه صفري (`<0.1%/يوم`) |

### 4. 🛡️ الأمان والامتثال لـ Google Play 2025–2026 (Security & Compliance)
- **التوقيع التشفيري:** `app-release.aab` ← **`jar verified.`** • `app-release.apk` ← **`apksigner Verifies (v2)`**.
- **الامتثال الصارم للأذونات (`aapt2 dump permissions`):** `compileSdk = 36`, `minSdk = 24`, `targetSdk = 36` (Android 16 Edge-to-Edge كامل) • **`0` `FOREGROUND_SERVICE`** • **`0` `SCHEDULE_EXACT_ALARM`** • **`0` `USE_EXACT_ALARM`** • `allowBackup="false"` • `usesCleartextTraffic="false"` • حذف `WebViewActivity` غير المحمية • `android.hardware.wifi required="false"`.
- **أمن قاعدة البيانات السحابية (`027f`):** `37` جدولاً محمياً بـ `RLS` (`43` سياسة)، هبوط دوال `anon` إلى **`12` فقط** (جميعها ضرورية للضيوف أو `RLS`)، `0` تسريب على `admin_*` / `_*` / `027e` / `027f`، `0` أسرار في Git (`SECRET_HITS = 0`)، وسياسة خصوصية حية ومحدّثة على `privacy-policy` (`HTTP 200`).
- **استرجاع تقارير الأعطال (`Crashlytics / Play Console Deobfuscation`):** `proguard.map` و`3` جداول رموز `libflutter.so.sym` مدمجة تلقائياً داخل `BUNDLE-METADATA` في الـ AAB، بالإضافة لأرشفة محلية محمية في `.release_archives/v1.4.2+28/` (`mapping.txt`: `14.04 MB`، `SHA-256: DC5CEC9703BEF53D3CE44A1E73012D6EEBE3FD8341F57FB09CAB7FB971D1D5C3`).

---

## 4️⃣ ملاحظات الشفافية الفنية والتوصيات التشغيلية للمرحلة القادمة

1. **خطوة النشر على Google Play (`v1.4.2+28`):**
   - ارفع [`build/app/outputs/bundle/release/app-release.aab`](../../build/app/outputs/bundle/release/app-release.aab) (`versionCode = 28`، `1.4.2`) ليتجاوز `1.4.1+27`.
   - **لا ترفع `app_release_config.latest_version_code` في لوحة الإدارة من `25` إلى `28` إلا بعد موافقة Google Play وظهور `1.4.2` متاحاً للتحديث فعلياً للجمهور** حتى لا يتلقى اللاعبون إشعار تحديث قبل توفره.
2. **سلوك الأجهزة الصينية (Xiaomi MIUI / Oppo ColorOS / Huawei):**
   - أضفنا بالفعل `QUICKBOOT_POWERON` و`ensureArmed` وتنبيهاً واضحاً للمستخدم داخل `FloatingZikrSettingsSheet` حول خيار «النوافذ المنبثقة في الخلفية»؛ هذا هو الحد الأقصى المسموح به رسمياً دون خرق سياسات Google Play (بدون `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` المحظور).
3. **فرصة تحسين اختيارية مستقبلاً (ليست عيباً حالياً):**
   - يمكن في إصدار `1.5.0+29` إضافة زر مباشر لفتح صفحة إعدادات الإشعارات في أندرويد (`ACTION_APP_NOTIFICATION_SETTINGS`) في حال رفض المستخدم إذن `POST_NOTIFICATIONS` مرتين (حيث يمنع أندرويد إعادة إظهار مربع الحوار تلقائياً).
   - استكمال خارطة الطريق المعتمدة: **الخطة `19`** (`1.5.0+29` — منظومة الدخل الحلال وVIP عبر Google Play Billing + Redeem Codes) ثم **الخطة `18`** (حوكمة الكتائب المتقدمة) ثم **الخطة `14`** (المواسم الهجرية) ثم **الخطة `16`** (خزانة السيرة التفاعلية).
