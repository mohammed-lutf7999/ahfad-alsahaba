// Single source of truth for all 26 Global Feature Flags, Per-Player Tri-State
// overrides (+ bypass_maintenance), and 1-tap permission presets.

export const GLOBAL_FEATURE_FLAGS = [
  // Core gameplay & content flags (18)
  { id: 'flag-online-multiplayer', key: 'online_multiplayer', group: 'core', playerTier: 'primary', title: 'المباريات الأونلاين السريعة ⚔️', desc: 'تشغيل أو إيقاف الميدان المباشر وزر الأونلاين السريع' },
  { id: 'flag-conquest-map', key: 'conquest_map', group: 'core', playerTier: 'primary', title: 'خريطة الفتوحات 2.5D 🗺️', desc: 'فتح أو قفل طور حملة الفتوحات التاريخية' },
  { id: 'flag-puzzle-oasis', key: 'puzzle_oasis', group: 'core', playerTier: 'primary', title: 'واحة الألغاز والكلمات الإسلامية 🌴', desc: 'فتح أو قفل قسم واحة الألغاز والكلمات ولغز اليوم الذهبي' },
  { id: 'flag-multi-mode-puzzles', key: 'multi_mode_puzzles', group: 'core', playerTier: 'primary', title: 'محرك الأنماط التفاعلية المتعددة ✨', desc: 'تفعيل عجلة الحروف والكلمات المتقاطعة والتوصيل داخل الخريطة والمسابقات (عند الإيقاف تعود للخيارات المتعددة فوراً)' },
  { id: 'flag-daily-challenges', key: 'daily_challenges', group: 'core', playerTier: 'primary', title: 'تحدي اليوم ومهام الأسبوع 📅', desc: 'إظهار أو إخفاء تحدي اليوم الموحّد ومهام الأسبوع' },
  { id: 'flag-knights-store', key: 'knights_store', group: 'core', playerTier: 'primary', title: 'سوق الفرسان 🛍️', desc: 'قفل أو فتح المتجر الملكي والألقاب والثيمات' },
  { id: 'flag-islamic-library', key: 'islamic_library', group: 'core', playerTier: 'advanced', title: 'المكتبة الإسلامية 📖', desc: 'إتاحة أو إغلاق قسم المكتبة والقصص والأذكار' },
  { id: 'flag-ghost-matches', key: 'ghost_matches', group: 'core', playerTier: 'advanced', title: 'محرك معارك الأشباح 👻', desc: 'السقوط للبوت المحلي فقط عند الإيقاف' },
  { id: 'flag-private-rooms', key: 'private_rooms', group: 'core', playerTier: 'advanced', title: 'غرف التحدي الخاصة 🔑', desc: 'إتاحة أو إغلاق إنشاء والانضمام للغرف السداسية' },
  { id: 'flag-local-multiplayer', key: 'local_multiplayer', group: 'core', playerTier: 'advanced', title: 'التحدي المحلي / البلوتوث 📡', desc: 'إتاحة اللعب الجماعي المحلي بين جهازين بدون إنترنت' },
  { id: 'flag-global-leaderboard', key: 'global_leaderboard', group: 'core', playerTier: 'advanced', title: 'لوحة المتصدرين العالمية 🏆', desc: 'إظهار أو إخفاء شاشة الترتيب العالمي' },
  { id: 'flag-wise-teacher', key: 'wise_teacher_mode', group: 'core', playerTier: 'advanced', title: 'وضع المعلم الحكيم 🧠', desc: 'التحكم السحابي بميزة مراجعة الأخطاء والإضاءة التاريخية' },
  { id: 'flag-viral-share-cards', key: 'viral_share_cards', group: 'core', playerTier: 'advanced', title: 'البطاقات الفيروسية المصوّرة 🖼️', desc: 'تفعيل أو إيقاف مشاركة بطاقات النصر والحكم كصور' },
  { id: 'flag-floating-zikr-capsule', key: 'floating_zikr_capsule', group: 'core', playerTier: 'advanced', title: 'كبسولة الذكر العائمة 📿', desc: 'التحكم السحابي بميزة كبسولة الأذكار ومقولات السلف' },
  { id: 'flag-home-widget', key: 'home_widget', group: 'core', playerTier: 'advanced', title: 'ودجت الشاشة الرئيسية 📱', desc: 'إظهار أو إخفاء خيار تثبيت ودجت «مخطوطة اليوم»' },
  { id: 'flag-show-event-banner', key: 'show_event_banner', group: 'core', playerTier: 'advanced', title: 'بانر الأحداث الديناميكية 🎉', desc: 'إظهار أو إخفاء شريط الموسم النشط في الشاشة الرئيسية' },
  { id: 'flag-royal-inbox', key: 'royal_inbox', group: 'core', playerTier: 'advanced', title: 'صندوق البريد الملكي 📬', desc: 'إتاحة صندوق الرسائل والهدايا داخل قائمة اللاعب' },
  { id: 'flag-live-ping', key: 'live_announcement_ping', group: 'core', playerTier: 'advanced', title: 'النبضة اللحظية للرسائل ⚡', desc: 'تحديث فوري (<1ث) ما دام المتصلون المتزامنون < 150؛ أوقفه عند 150–170 لحجز سقف 200 اتصال Realtime للمعارك والدردشة' },

  // Social & moderation flags (8)
  { id: 'flag-diwan-chat', key: 'diwan_chat', group: 'social', playerTier: 'primary', title: 'ديوان الأحفاد (الدردشة العامة) 💬', desc: 'فتح أو إيقاف الدردشة العامة وتحديات الفرسان' },
  { id: 'flag-guilds-arenas', key: 'guilds_arenas', group: 'social', playerTier: 'primary', title: 'الكتائب والبطولات الجماعية 🛡️', desc: 'التحكم بنظام الكتائب وغرف البطولات الحية' },
  { id: 'flag-guild-chat', key: 'guild_chat', group: 'social', playerTier: 'advanced', title: 'دردشة الكتيبة/القبيلة الخاصة 🏕️', desc: 'فتح أو إغلاق الديوان المغلق لأعضاء كل كتيبة' },
  { id: 'flag-friendships', key: 'friendships', group: 'social', playerTier: 'advanced', title: 'طلبات وقائمة الأصدقاء 🤝', desc: 'السماح بإضافة الأصدقاء وإرسال الدعوات الخاصة' },
  { id: 'flag-private-chat', key: 'private_chat', group: 'social', playerTier: 'primary', title: 'المحادثات الخاصة (1-لـ-1) ✉️', desc: 'فتح أو إغلاق الدردشة الخاصة بين الأصدقاء المتبادلين' },
  { id: 'flag-private-chat-free-text', key: 'private_chat_free_text', group: 'social', playerTier: 'primary', title: 'الكتابة الحرة في الخاص ✍️', desc: 'عند إيقافها تقتصر المحادثة الخاصة على العبارات الجاهزة والدعوات' },
  { id: 'flag-quick-phrases', key: 'quick_phrases', group: 'social', playerTier: 'advanced', title: 'عبارات الفرسان في النزالات 🗣️', desc: 'إتاحة إرسال واستقبال عبارات الفروسية السريعة' },
  { id: 'flag-live-arena-host-restricted', key: 'live_arena_host_restricted', group: 'social', playerTier: 'none', title: 'حصر البطولات الحية بالمعلمين والمشرفين 🎓', desc: 'قصر إنشاء البطولة الحية على المفوّضين فقط' },
];

export const PER_PLAYER_EXTRA_FLAGS = [
  { key: 'bypass_maintenance', playerTier: 'advanced', title: 'استثناء وضع الصيانة الطارئ 🧪', desc: 'السماح للاعب بالدخول للتجربة أثناء الصيانة الشاملة' },
];

export const PER_PLAYER_PRIMARY_KEYS = GLOBAL_FEATURE_FLAGS.filter((f) => f.playerTier === 'primary');

export const PER_PLAYER_ADVANCED_KEYS = [
  ...GLOBAL_FEATURE_FLAGS.filter((f) => f.playerTier === 'advanced'),
  ...PER_PLAYER_EXTRA_FLAGS,
];

export const PERMISSION_PRESETS = {
  teacher: {
    label: '🎓 معلم / قائد',
    hostArena: 'allowed',
    overrides: {
      diwan_chat: true,
      guilds_arenas: true,
      guild_chat: true,
      private_chat: true,
      private_chat_free_text: true,
    },
  },
  beta: {
    label: '🧪 مختبر بيتّا',
    hostArena: 'inherit',
    overrides: {
      bypass_maintenance: true,
      conquest_map: true,
      daily_challenges: true,
      private_chat: true,
      private_chat_free_text: true,
      floating_zikr_capsule: true,
    },
  },
  social_restricted: {
    label: '🔇 تقييد اجتماعي',
    hostArena: 'denied',
    overrides: {
      diwan_chat: false,
      guild_chat: false,
      friendships: false,
      private_chat: false,
      private_chat_free_text: false,
    },
  },
  reset: {
    label: '♻️ افتراضي',
    hostArena: 'inherit',
    overrides: {},
  },
};
