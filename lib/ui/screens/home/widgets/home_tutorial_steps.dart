import 'package:flutter/material.dart';
import '../../../../core/app_routes.dart';
import '../../../../data/services/app_control_service.dart';
import '../../../widgets/coach_mark_overlay.dart';
import '../../glory/glory_road_screen.dart';
import '../../library_screen.dart';
import '../../store/knights_store_screen.dart';

/// Handles RoyalBottomNavBar tab routing with sovereign feature-flag guards.
Future<bool> handleHomeBottomNavTap(BuildContext context, int index) async {
  if (index == 0) return false;
  if (index == 1) {
    if (!AppControlService.instance.isFeatureEnabled('islamic_library')) {
      _showClosedNotice(context, 'المكتبة الإسلامية متوقفة مؤقتاً للصيانة 📚');
      return false;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LibraryScreen()),
    );
    return true;
  }
  if (index == 2) {
    await Navigator.pushNamed(context, AppRoutes.challenge);
    return true;
  }
  if (index == 3) {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GloryRoadScreen()),
    );
    return true;
  }
  if (index == 4) {
    if (!AppControlService.instance.isFeatureEnabled('knights_store')) {
      _showClosedNotice(context, 'سوق الفرسان مغلق مؤقتاً للصيانة والتحديث 🛡️');
      return false;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const KnightsStoreScreen()),
    );
    return true;
  }
  return false;
}

void _showClosedNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// Builds the 6-step interactive onboarding CoachMark sequence for `HomeScreen`.
List<CoachMarkStep> buildHomeTutorialSteps({
  required GlobalKey profileKey,
  required GlobalKey startKey,
  required GlobalKey quoteKey,
  required GlobalKey challengeKey,
  required GlobalKey libraryKey,
  required GlobalKey achievementsKey,
}) {
  return [
    CoachMarkStep(
      key: profileKey,
      title: 'ملفك الشخصي',
      description: 'اضغط هنا لتعديل اسمك وصورتك الرمزية ومتابعة مستواك.',
      shape: BoxShape.rectangle,
    ),
    CoachMarkStep(
      key: startKey,
      title: 'ابدأ المسابقة',
      description: 'ابدأ هنا للإجابة على أسئلة إسلامية ممتعة وتنمية معرفتك.',
      shape: BoxShape.rectangle,
    ),
    CoachMarkStep(
      key: quoteKey,
      title: 'نور وهداية',
      description: 'تزود يومياً بأقوال مأثورة وحكم من السلف الصالح.',
      shape: BoxShape.rectangle,
    ),
    CoachMarkStep(
      key: challengeKey,
      title: 'التحدي والإعدادات',
      description:
          'تحدَّ أصدقاءك واختبر معلوماتك، أو خصص التطبيق بما يناسبك من هنا.',
      shape: BoxShape.circle,
    ),
    CoachMarkStep(
      key: libraryKey,
      title: 'المكتبة الإسلامية',
      description: 'تصفح قصص الصحابة والسلف الصالح لإثراء ثقافتك.',
      shape: BoxShape.rectangle,
    ),
    CoachMarkStep(
      key: achievementsKey,
      title: 'إنجازاتك',
      description: 'تابع تقدمك واحصل على جوائز وأوسمة عند إتمام المستويات.',
      shape: BoxShape.circle,
    ),
  ];
}
