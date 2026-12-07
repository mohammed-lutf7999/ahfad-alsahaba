import 'package:flutter/material.dart';
import '../../../core/app_theme.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/local/shared_prefs_service.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/chat_service.dart';
import '../../../data/services/conquest/conquest_campaign_service.dart';
import '../../../data/services/daily_challenge_service.dart';
import '../../../data/services/friends_and_dm_service.dart';
import '../../../data/services/puzzle_oasis_service.dart';
import '../../widgets/app_snackbar.dart';

void showSettingsResetDialog(
  BuildContext context, {
  required VoidCallback onResetComplete,
}) {
  final customTheme = AppCustomTheme.of(context);
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: customTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: customTheme.borderAccent),
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.warning_rounded, color: AppTheme.errorColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'تأكيد إعادة التعيين',
              textAlign: TextAlign.center,
              style: TextStyle(color: customTheme.textLight),
            ),
          ),
        ],
      ),
      content: Text(
        'سيتم حذف جميع بيانات التقدم والنقاط. هل أنت متأكد؟',
        textAlign: TextAlign.center,
        style: TextStyle(color: customTheme.textMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            'إلغاء',
            style: TextStyle(color: customTheme.sovereignAccent),
          ),
        ),
        ElevatedButton(
          onPressed: () async {
            await SharedPrefsService.resetAllProgress();
            await ConquestCampaignService.instance.clearLocalState(
              removeAllStoredKeys: true,
            );
            await DailyChallengeService.instance.clearLocalState();
            await FriendsAndDmService.instance.clearLocalState();
            await ChatService.instance.clearLocalState();
            await PuzzleOasisService.instance.clearLocalState(
              allProfiles: true,
            );
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (!context.mounted) return;
            AppSnackBar.success(context, 'تم إعادة تعيين جميع البيانات بنجاح');
            onResetComplete();
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor),
          child: const Text('حذف', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}

void showSettingsPrivacyPolicyDialog(BuildContext context) {
  final customTheme = AppCustomTheme.of(context);
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: customTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: customTheme.borderAccent),
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.privacy_tip_rounded, color: customTheme.sovereignAccent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'سياسة الخصوصية وأمان البيانات',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: customTheme.textLight,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'نحن في تطبيق "معركة أحفاد الصحابة" نلتزم بأعلى معايير حماية خصوصيتك وبياناتك وفق سياسات Google Play:\n\n'
              '1. البيانات المجمعة:\n'
              '• الاسم والبريد الإلكتروني (اختيارياً عند تسجيل الدخول بحساب Google لحفظ تقدمك السحابي فقط).\n'
              '• درجات وإنجازات المسابقة وتصنيفك في لوحة الشرف.\n\n'
              '2. اللعب بدون إنترنت:\n'
              '• التطبيق يعمل بالكامل دون الحاجة لإنترنت في نمط اللعب الفردي والتحدي القريب (Nearby).\n\n'
              '3. مشاركة البيانات:\n'
              '• لا نشارك أي بيانات شخصية مع أطراف ثالثة أو شبكات إعلانية.\n'
              '• جميع الاتصالات السحابية مشفرة ببروتوكول HTTPS/WSS الآمن.\n\n'
              '4. التحكم في بياناتك وحذفها:\n'
              '• يمكنك في أي وقت إعادة تعيين بياناتك محلياً أو حذف حسابك وبياناتك السحابية نهائياً من زر "حذف الحساب والبيانات".',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: customTheme.readingText,
              ),
            ),
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext),
          style: ElevatedButton.styleFrom(
            backgroundColor: customTheme.sovereignAccent,
            foregroundColor: customTheme.onAccent,
          ),
          child: Text(
            'موافق',
            style: TextStyle(
              color: customTheme.onAccent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
}

void showSettingsDeleteAccountDialog(
  BuildContext context, {
  required VoidCallback onDeleteComplete,
}) {
  final customTheme = AppCustomTheme.of(context);
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: customTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: customTheme.borderAccent),
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.delete_forever_rounded, color: AppTheme.errorColor),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'تأكيد حذف الحساب والبيانات',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: customTheme.textLight,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        'سيتم حذف تقدمك السحابي وتصنيفك في لوحة الشرف وبيانات ملفك الشخصي نهائياً وبلا رجعة. هل أنت متأكد؟',
        textAlign: TextAlign.center,
        style: TextStyle(color: customTheme.textMuted, fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            'إلغاء',
            style: TextStyle(color: customTheme.sovereignAccent),
          ),
        ),
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(dialogContext);
            AppSnackBar.info(context, 'جارٍ حذف الحساب والبيانات...');

            await AuthService().deleteAccountAndData();

            if (context.mounted) {
              AppSnackBar.success(
                context,
                'تم حذف الحساب وجميع البيانات بنجاح',
              );
              onDeleteComplete();
            }
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor),
          child: const Text(
            'حذف نهائي',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}
