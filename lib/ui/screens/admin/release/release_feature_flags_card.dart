import 'package:flutter/material.dart';

import '../../../../core/sound_service.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../widgets/admin_ui_kit.dart';

/// All 26 Sovereign Global Feature Flags managed from Mobile & Web Admin.
class ReleaseFeatureFlagsCard extends StatelessWidget {
  final Map<String, bool> flags;
  final void Function(String key, bool value) onFlagChanged;

  const ReleaseFeatureFlagsCard({
    super.key,
    required this.flags,
    required this.onFlagChanged,
  });

  static const List<({String key, String title, String subtitle})> flagSpecs = [
    (
      key: 'online_multiplayer',
      title: 'المباريات الأونلاين السريعة ⚔️',
      subtitle: 'تفعيل أو إيقاف الميدان المباشر',
    ),
    (
      key: 'ghost_matches',
      title: 'محرك معارك الأشباح المسجّلة 👻',
      subtitle: 'السقوط للبوت المحلي فقط عند الإيقاف',
    ),
    (
      key: 'private_rooms',
      title: 'غرف التحدي الخاصة 🏰',
      subtitle: 'إتاحة أو قفل غرف الأصدقاء السداسية',
    ),
    (
      key: 'knights_store',
      title: 'سوق الفرسان (المتجر) 🛒',
      subtitle: 'فتح أو إغلاق تبويب وشاشات المتجر',
    ),
    (
      key: 'show_event_banner',
      title: 'بانر الأحداث الديناميكية 🎯',
      subtitle: 'إظهار أو إخفاء شريط الفعاليات في الرئيسية',
    ),
    (
      key: 'daily_challenges',
      title: 'التحدي اليومي والمهام الأسبوعية 🌟',
      subtitle: 'إظهار التحدي اليومي ومهام الجمعة في التطبيق',
    ),
    (
      key: 'royal_inbox',
      title: 'صندوق البريد الملكي 📬',
      subtitle: 'تفعيل أو إيقاف صندوق الرسائل والهدايا للاعبين',
    ),
    (
      key: 'live_announcement_ping',
      title: 'النبضة اللحظية للرسائل ⚡',
      subtitle: 'أبقِه مفعّلاً ما دام المتصلون المتزامنون < 150؛ أوقفه عند 150–170 لحجز سقف 200 اتصال Realtime للمعارك والدردشة',
    ),
    (
      key: 'wise_teacher_mode',
      title: 'وضع المعلم الحكيم 🧠',
      subtitle: 'التحكم المركزي بميزة مراجعة الأخطاء والإضاءة التاريخية',
    ),
    (
      key: 'diwan_chat',
      title: 'ديوان الأحفاد (الدردشة العامة) 💬',
      subtitle: 'فتح أو إيقاف غرفة التواصل الجماعي وتحديات الديوان',
    ),
    (
      key: 'guilds_arenas',
      title: 'الكتائب والبطولات الجماعية 🛡️',
      subtitle: 'تفعيل أو إيقاف نظام الكتائب وغرف البطولات الحية',
    ),
    (
      key: 'quick_phrases',
      title: 'عبارات الفرسان السريعة في النزالات 💬',
      subtitle: 'إتاحة إرسال واستقبال عبارات الفروسية في المعارك',
    ),
    (
      key: 'live_arena_host_restricted',
      title: 'حصر إنشاء البطولات الحية بالمعلمين والمشرفين 🎓',
      subtitle: 'قصر زر إنشاء البطولة على المشرفين أو المعلمين المفوّضين',
    ),
    (
      key: 'conquest_map',
      title: 'خريطة الفتوحات الإسلامية 2.5D 🗺️',
      subtitle: 'فتح أو إغلاق حملة الفتوحات والصولات والمخطوطات',
    ),
    (
      key: 'puzzle_oasis',
      title: 'واحة الألغاز والكلمات الإسلامية 🌴',
      subtitle: 'فتح أو إغلاق قسم واحة الألغاز والكلمات ولغز اليوم الذهبي',
    ),
    (
      key: 'multi_mode_puzzles',
      title: 'محرك الأنماط التفاعلية المتعددة ✨',
      subtitle: 'تفعيل عجلة الحروف والكلمات المتقاطعة والتوصيل (عند الإيقاف يعود للخيارات المتعددة فوراً)',
    ),
    (
      key: 'islamic_library',
      title: 'المكتبة الإسلامية والأذكار والقصص 📚',
      subtitle: 'فتح أو إغلاق تبويب المكتبة ومحتوياتها',
    ),
    (
      key: 'viral_share_cards',
      title: 'بطاقات المشاركة البصرية الأندلسية 🖼️',
      subtitle: 'إتاحة مشاركة بطاقات النصر والحكم كصور PNG',
    ),
    (
      key: 'floating_zikr_capsule',
      title: 'كبسولة الذكر العائمة والإشعارات الذكية ✨',
      subtitle: 'السماح بتفعيل الكبسولة العائمة وذكر السلف',
    ),
    (
      key: 'home_widget',
      title: 'ودجت «مخطوطة اليوم» للشاشة الرئيسية 📌',
      subtitle: 'إظهار خيار تثبيت ودجت الشاشة الرئيسية في الإعدادات',
    ),
    (
      key: 'local_multiplayer',
      title: 'التحدي المحلي بالبلوتوث / القريب 📡',
      subtitle: 'تفعيل أو إيقاف المنافسة بدون إنترنت مع الأجهزة القريبة',
    ),
    (
      key: 'global_leaderboard',
      title: 'لوحة الترتيب العالمي للأحفاد 🌍',
      subtitle: 'إتاحة عرض الترتيب العالمي للفرسان',
    ),
    (
      key: 'friendships',
      title: 'نظام الصداقات المتبادلة (SAH-XXXX) 🤝',
      subtitle: 'السماح بإضافة الأصدقاء وإرسال وقبول طلبات الصداقة',
    ),
    (
      key: 'guild_chat',
      title: 'ديوان الكتيبة (دردشة القبيلة الخاصة) 🏕️',
      subtitle: 'إتاحة غرفة الدردشة الخاصة بأعضاء كل كتيبة',
    ),
    (
      key: 'private_chat',
      title: 'المحادثات الخاصة (1-to-1 بين الأصدقاء) ✉️',
      subtitle: 'تشغيل أو إيقاف المحادثات الخاصة بالكامل لجميع اللاعبين',
    ),
    (
      key: 'private_chat_free_text',
      title: 'الكتابة الحرة داخل المحادثات الخاصة ✍️',
      subtitle: 'عند إيقافها تُقتصر المحادثة الخاصة على العبارات الجاهزة والدعوات',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return AdminSectionCard(
      title: 'أعلام التحكم السيادي الفوري (26 ميزة)',
      icon: Icons.tune_rounded,
      child: Column(
        children: [
          for (final spec in flagSpecs)
            SwitchListTile.adaptive(
              key: Key('flag_${spec.key}'),
              contentPadding: EdgeInsets.zero,
              activeColor: accent,
              title: Text(
                spec.title,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                spec.subtitle,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 11.5,
                ),
              ),
              value: flags[spec.key] ?? true,
              onChanged: (val) {
                SoundService().playClick();
                onFlagChanged(spec.key, val);
              },
            ),
        ],
      ),
    );
  }
}
