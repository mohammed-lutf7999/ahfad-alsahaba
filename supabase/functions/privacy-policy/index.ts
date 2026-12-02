import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const htmlContent = `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>سياسة الخصوصية - معركة أحفاد الصحابة: مسابقات</title>
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
      line-height: 1.8;
      color: #333;
      max-width: 820px;
      margin: 0 auto;
      padding: 24px;
      background-color: #f9f9f9;
    }
    .container {
      background: #ffffff;
      padding: 36px;
      border-radius: 12px;
      box-shadow: 0 4px 12px rgba(0,0,0,0.06);
    }
    h1 { color: #1a365d; border-bottom: 2px solid #D4AF37; padding-bottom: 12px; }
    h2 { color: #2b6cb0; margin-top: 28px; }
    .updated { color: #718096; font-size: 0.9em; margin-bottom: 20px; }
    ul { padding-right: 20px; }
    li { margin-bottom: 8px; }
    .notice-box {
      background: #fffbeb;
      padding: 16px;
      border-radius: 8px;
      border-right: 4px solid #D4AF37;
      margin-top: 16px;
    }
    .contact-box {
      background: #edf2f7;
      padding: 16px;
      border-radius: 8px;
      border-right: 4px solid #D4AF37;
      margin-top: 24px;
    }
    .en-section {
      direction: ltr;
      text-align: left;
      margin-top: 40px;
      border-top: 2px dashed #cbd5e0;
      padding-top: 30px;
    }
  </style>
</head>
<body>
  <div class="container">
    <h1>سياسة الخصوصية - معركة أحفاد الصحابة: مسابقات</h1>
    <p class="updated">تاريخ آخر تحديث: 1 ديسمبر 2026</p>

    <p>أهلاً بك في تطبيق ولعبة <strong>معركة أحفاد الصحابة: مسابقات</strong> ("نحن"، "التطبيق"). نحن نحترم خصوصيتك ونلتزم بحماية بياناتك الشخصية وفقاً لأعلى المعايير والشفافية الكاملة.</p>

    <h2>1. المعلومات التي نجمعها</h2>
    <p>نجمع الحد الأدنى الضروري من البيانات لتشغيل اللعبة والمنافسات والميزات الاجتماعية الاختيارية:</p>
    <ul>
      <li><strong>معلومات الملف الشخصي:</strong> الاسم المستعار أو اللقب الذي يختاره اللاعب، والأيقونة الرمزية (Avatar)، وكود اللاعب العام.</li>
      <li><strong>بيانات التنافس والتقدّم:</strong> النقاط، الكؤوس، تقدم خريطة الفتوحات، ملخص تحدي اليوم، المقتنيات، وسجلات النزالات.</li>
      <li><strong>البريد الإلكتروني (اختياري):</strong> عند تسجيل الدخول بحساب Google لحفظ التقدم والمشاركة في الميزات السحابية والاجتماعية.</li>
      <li><strong>الرسائل والمحتوى الذي ينشئه المستخدم (UGC):</strong> رسائل «ديوان الأحفاد»، ودردشة الكتيبة، وقائمة الأصدقاء، والمحادثات الخاصة بين الأصدقاء المتبادلين عند استخدامك لهذه الميزات.</li>
    </ul>

    <h2>2. سياسة المحادثات والرقابة والأمان المجتمعي</h2>
    <div class="notice-box">
      <p><strong>إفصاح صريح حول المحادثات (الديوان، الكتائب، والمحادثات الخاصة):</strong></p>
      <ul>
        <li>لا تُشفّر الرسائل بتشفير «من طرف لطرف (E2EE)»؛ بل تُنقل عبر اتصال مشفّر <strong>HTTPS / TLS</strong> وتُحفظ على خوادم Supabase المحمية بسياسات الوصول (RLS).</li>
        <li><strong>الفلترة والمراجعة الإدارية:</strong> حفاظاً على بيئة إسلامية آمنة وخالية من الإساءة أو التحرش أو الروابط الضارة، تخضع جميع الرسائل للفلترة الآلية للأخلاق، ويملك مالك التطبيق المصرّح له صلاحية مراجعة المحادثات والبلاغات (مع توثيق كل إجراء في سجل التدقيق) للتعامل مع المخالفات وحماية اللاعبين.</li>
        <li><strong>الحذف التلقائي (TTL):</strong> تُحذف رسائل الديوان العام ودردشة الكتائب تلقائياً بعد <strong>24 ساعة</strong>، وتُحذف رسائل المحادثات الخاصة تلقائياً بعد <strong>14 يوماً</strong> (وتُحفظ الرسائل المُبلَّغ عنها فقط لمدة <strong>30 يوماً</strong> لحين استكمال المراجعة الإدارية).</li>
        <li><strong>تحكّم اللاعب الكامل:</strong> تقتصر المحادثات الخاصة على الأصدقاء المتبادلين فقط، ويمكنك في أي وقت <strong>إغلاق الرسائل الخاصة نهائياً</strong> من الإعدادات، أو <strong>حظر أي مستخدم والإبلاغ عنه فوراً</strong>.</li>
      </ul>
    </div>

    <h2>3. كيف نستخدم معلوماتك</h2>
    <ul>
      <li>تمكين خوض المنافسات والمباريات المباشرة والتواصل الآمن بين الأصدقاء وأعضاء الكتائب.</li>
      <li>عرض أسماء الفائزين وتحديث ترتيب لوحة الشرف والمتصدرين العالمية.</li>
      <li><strong>لا نقوم إطلاقاً</strong> ببيع أو تأجير أو مشاركة بياناتك أو محادثاتك مع أي أطراف ثالثة أو شركات إعلانية.</li>
    </ul>

    <h2>4. أمان البيانات وخصوصية الأطفال</h2>
    <p>تُنقل كافة البيانات عبر تشفير <strong>HTTPS / TLS</strong> وتُحفظ وفق قواعد <strong>Row Level Security</strong>. لا نجمع مواقع جغرافية أو بيانات مالية حساسة، ونوفر خيار إغلاق المحادثات الخاصة بالكامل لحماية الأطفال والعائلات.</p>

    <h2>5. طلب حذف الحساب والبيانات (Data Deletion)</h2>
    <p>يحق لأي مستخدم حذف حسابه وكافة بياناته وسجلاته (بما فيها الأصدقاء والمحادثات الخاصة وتقدم الفتوحات) مباشرة من داخل التطبيق (الإعدادات ← حذف الحساب والبيانات) أو عبر البريد الإلكتروني:</p>
    <div class="contact-box">
      <p><strong>طريقة طلب حذف البيانات:</strong></p>
      <p>يمكنك الحذف الفوري من داخل شاشة الإعدادات في التطبيق، أو مراسلتنا عبر البريد الإلكتروني:<br>
      📧 <strong>omnitech9n@gmail.com</strong> مع كتابة الموضوع: <em>"طلب حذف بيانات الحساب"</em>.<br>
      سيتم حذف كافة البيانات المرتبطة بحسابك نهائياً خلال مدة أقصاها 7 أيام عمل.</p>
    </div>

    <div class="en-section">
      <h2>Privacy Policy (English Summary)</h2>
      <p><strong>Ahfad Al-Sahaba: Battle</strong> collects minimal data (display name, optional Google email, gameplay progress, and optional social messages) strictly to operate gameplay, leaderboards, and community features. We never sell or share user data with third parties.</p>
      <p><strong>Community Chat &amp; Private Messages Disclosure:</strong> All traffic is encrypted in transit via HTTPS/TLS and stored securely on Supabase servers (chats are <em>not</em> end-to-end encrypted). To maintain a safe, abuse-free environment, all public, guild, and mutual-friend private messages pass through automated ethics filtering and may be reviewed by the authorized application owner for safety, policy enforcement, and report resolution (all administrative reviews are audit-logged). Public and guild chat messages expire automatically after <strong>24 hours</strong>, and private messages expire automatically after <strong>14 days</strong> (reported messages are preserved up to <strong>30 days</strong> during moderation review). Users can disable private messages at any time in Settings, instantly block/report other users, or permanently delete their account and all social/gameplay data in-app or by emailing <strong>omnitech9n@gmail.com</strong>.</p>
    </div>
  </div>
</body>
</html>`;

serve((_req) => {
  return new Response(htmlContent, {
    status: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
    },
  });
});
