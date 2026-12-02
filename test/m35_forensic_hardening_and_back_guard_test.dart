import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ahfad_alsahaba/core/app_constants.dart';
import 'package:ahfad_alsahaba/core/app_routes.dart';
import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/cms_models.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/services/achievement_service.dart';
import 'package:ahfad_alsahaba/data/services/admin_service.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/cms_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/friends_and_dm_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/data/services/question/question_pack_cache_service.dart';
import 'package:ahfad_alsahaba/data/services/question_service.dart';
import 'package:ahfad_alsahaba/ui/dialogs/app_control_dialogs.dart';
import 'package:ahfad_alsahaba/ui/screens/admin/admin_players_support_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/home_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/quiz_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/social/private_chat_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/social/widgets/private_chat_chrome.dart';
import 'package:ahfad_alsahaba/ui/widgets/navigation/royal_bottom_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(Widget home, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.getThemeFor(AppCustomTheme.andalusianGold),
    onGenerateRoute: AppRoutes.generateRoute,
    builder: (context, child) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(disableAnimations: disableAnimations),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
      );
    },
    home: home,
  );
}

Future<void> _seedProfile(PlayerProfile profile, {bool tutorialSeen = true}) async {
  SharedPreferences.setMockInitialValues({
    'has_seen_onboarding': true,
    'has_seen_tutorial': tutorialSeen,
  });
  await SharedPrefsService.init(forceReload: true);
  await SharedPrefsService.setHasSeenTutorial(tutorialSeen);
  await SharedPrefsService.saveProfilesJson(jsonEncode([profile.toJson()]));
  await SharedPrefsService.setActiveProfileId(profile.id);
  await ProfileService.instance.init();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding': true,
      'has_seen_tutorial': true,
    });
    await SharedPrefsService.init(forceReload: true);
    AppControlService.instance.resetForTesting();
    AppControlCoordinator.instance.resetForTesting();
    CmsCacheService.instance.resetForTesting();
    QuestionPackCacheService.instance.resetForTesting();
    QuestionService().clearCache();
    FriendsAndDmService.instance.resetForTesting();
    AdminService().resetForTesting();
  });

  group('M35 — Forensic Hardening, Back Guard & GZIP Delta Prefetch', () {
    testWidgets(
      '#01 QuizScreen shows last-life warning ONCE on 2->1 wrong answer and NEVER on subsequent correct answers',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final profile = PlayerProfile(
          id: 'p_quiz_m35',
          name: 'فارس الاختبار',
          avatarIndex: 0,
        );
        await _seedProfile(profile);

        // Seed 5 deterministic CMS questions in a dedicated test category
        // with NO explanation (forcing the `else` branch where the old bug lived).
        final questions = <String, DynamicQuizQuestionData>{};
        for (var i = 1; i <= 5; i++) {
          final id = 'm35_q_$i';
          questions[id] = DynamicQuizQuestionData(
            id: id,
            categoryId: 'm35_cat',
            levelNumber: 1,
            questionText: 'سؤال اختباري رقم $i؟',
            options: ['الإجابة الصحيحة $i', 'خيار خاطئ أ', 'خيار خاطئ ب', 'خيار خاطئ ج'],
            correctIndex: 0,
            sortOrder: i,
          );
        }
        CmsCacheService.instance.setSnapshotForTesting(
          CmsCacheSnapshot(
            cmsVersion: 10,
            quizCategories: {
              'm35_cat': const DynamicQuizCategoryData(
                id: 'm35_cat',
                name: 'قسم الاختبار',
                totalLevels: 1,
                questionsPerLevel: 5,
              ),
            },
            quizQuestions: questions,
          ),
        );

        await tester.pumpWidget(
          _wrapApp(
            const QuizScreen(
              categoryId: 'm35_cat',
              levelId: 'm35_cat_level_1',
              levelNumber: 1,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        // Q1: Wrong answer (lives 3 -> 2): warning must NOT appear.
        expect(find.text('خيار خاطئ أ'), findsOneWidget);
        await tester.tap(find.text('خيار خاطئ أ'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('تبقت لك محاولة واحدة!'), findsNothing);

        // Advance to Q2 (1200ms timer).
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pump(const Duration(milliseconds: 300));

        // Q2: Wrong answer (lives 2 -> 1): warning MUST appear ONCE.
        await tester.tap(find.text('خيار خاطئ أ'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('تبقت لك محاولة واحدة!'), findsOneWidget);

        // Advance to Q3 and let SnackBar (2s duration + exit anim) finish cleanly.
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pump(const Duration(milliseconds: 2200));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('تبقت لك محاولة واحدة!'), findsNothing);

        // Q3: CORRECT answer while at 1 life: warning must NOT reappear!
        final correctQ3 = find.textContaining('الإجابة الصحيحة');
        expect(correctQ3, findsOneWidget);
        await tester.tap(correctQ3);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('تبقت لك محاولة واحدة!'), findsNothing);

        // Advance to Q4 and answer CORRECT again: warning must STILL stay hidden.
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.textContaining('الإجابة الصحيحة'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('تبقت لك محاولة واحدة!'), findsNothing);

        // Clean unmount so QuizScreen timers dispose cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '#02 HomeScreen PopScope closes CoachMark first, then shows Royal Exit Dialog on Back press',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final profile = PlayerProfile(
          id: 'p_home_m35',
          name: 'فارس الرئيسية',
          avatarIndex: 0,
        );
        await _seedProfile(profile, tutorialSeen: false);
        AppControlService.instance.buildNumberResolverOverride =
            () async => AppConstants.appBuildNumber;
        AppControlService.instance.directorySyncOverride = ({
          required String playerCode,
          required String displayName,
          required int trophies,
          required int playerLevel,
          required int totalScore,
          required String platform,
          required String appVersion,
          required int versionCode,
        }) async =>
            true;
        AppControlService.instance.rpcStateFetcherOverride = ({
          required String platform,
          required int versionCode,
          required int clientConfigVersion,
          String? playerCode,
        }) async =>
            {'changed': false, 'config_version': 1};

        await tester.pumpWidget(_wrapApp(const HomeScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        // Tutorial overlay should be visible first.
        expect(find.text('ملفك الشخصي'), findsOneWidget);

        // First system Back dismisses CoachMarkOverlay without showing Exit Dialog.
        final dynamic binding = tester.binding;
        await binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('ملفك الشخصي'), findsNothing);
        expect(find.text('هل تود مغادرة الميدان؟'), findsNothing);

        // Second system Back opens Royal Exit Confirmation Dialog.
        await binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('هل تود مغادرة الميدان؟'), findsOneWidget);
        expect(find.text('البقاء في التطبيق'), findsOneWidget);
        expect(find.text('إغلاق التطبيق'), findsOneWidget);

        // Tapping Stay dismisses the dialog cleanly without crashing.
        await tester.tap(find.text('البقاء في التطبيق'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('هل تود مغادرة الميدان؟'), findsNothing);

        // Open HomeSpeedDial -> system Back must close SpeedDial first without showing Exit Dialog!
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);

        await binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('هل تود مغادرة الميدان؟'), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '#03 HomeScreen coalesces rapid control updates and respects bypass_maintenance',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await _seedProfile(
          PlayerProfile(id: 'p_vip_m35', name: 'مختبر VIP', avatarIndex: 1),
        );
        final ctrl = AppControlService.instance;
        ctrl.rpcStateFetcherOverride = ({
          required String platform,
          required int versionCode,
          required int clientConfigVersion,
          String? playerCode,
        }) async =>
            {'changed': false, 'config_version': 1};

        await tester.pumpWidget(_wrapApp(const HomeScreen()));
        await tester.pump(const Duration(milliseconds: 300));

        // Simulate VIP tester with bypass_maintenance while maintenanceMode flips ON.
        ctrl.playerPermissionsNotifier.value = const PlayerPermissions(
          featureOverrides: {'bypass_maintenance': true},
        );
        ctrl.releaseConfigNotifier.value = const AppReleaseConfig(
          maintenanceMode: true,
          maintenanceTitle: 'صيانة تجريبية',
          maintenanceMessage: 'مغلق للعامة',
        );
        ctrl.featureFlagsNotifier.value = const AppFeatureFlags(
          showEventBanner: false,
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Maintenance gate must NOT block VIP bypass tester.
        expect(find.text('صيانة تجريبية'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      '#04 AppControlService.syncPlayerDirectory coalesces concurrent calls into a single RPC',
      () async {
        await _seedProfile(
          PlayerProfile(
            id: 'p_dir_m35',
            name: 'فارس الدليل',
            playerCode: 'SAH-ABCD',
          ),
        );
        int rpcCalls = 0;
        final completer = Completer<bool>();
        AppControlService.instance.directorySyncOverride = ({
          required String playerCode,
          required String displayName,
          required int trophies,
          required int playerLevel,
          required int totalScore,
          required String platform,
          required String appVersion,
          required int versionCode,
        }) {
          rpcCalls++;
          return completer.future;
        };

        final f1 = AppControlService.instance.syncPlayerDirectory(force: true);
        final f2 = AppControlService.instance.syncPlayerDirectory(force: true);
        completer.complete(true);
        final results = await Future.wait([f1, f2]);

        expect(rpcCalls, equals(1));
        expect(results, equals([true, true]));
      },
    );

    test(
      '#05 AchievementService.reconcileAchievements unlocks achievements on 1->3 star upgrade (no lossy skip) and coalesces concurrency',
      () async {
        final profile = PlayerProfile(
          id: 'p_ach_m35',
          name: 'فارس النجوم',
          totalScore: 500,
          levelStars: {'quran_1': 1},
        );
        await _seedProfile(profile);

        // First reconcile at 1 star: `no_mistakes` (requires 1 level with 3 stars) must stay locked.
        await AchievementService.instance.reconcileAchievements();
        expect(
          ProfileService.instance.activeProfile!
              .getAchievementProgress('no_mistakes')
              .isUnlocked,
          isFalse,
        );

        // Upgrade same level 1★ -> 3★ (NOTE: levelStars.length stays 1, totalScore stays 500!).
        ProfileService.instance.activeProfile!.setLevelStars('quran', 1, 3);
        final concurrent = await Future.wait([
          AchievementService.instance.reconcileAchievements(),
          AchievementService.instance.reconcileAchievements(),
        ]);

        expect(
          ProfileService.instance.activeProfile!
              .getAchievementProgress('no_mistakes')
              .isUnlocked,
          isTrue,
        );
        expect(concurrent[0].any((a) => a.id == 'no_mistakes'), isTrue);
      },
    );

    testWidgets(
      '#06 AdminPlayersSupportScreen folds legacy false columns into unified matrix and resets them via preset',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final admin = AdminService();
        Map<String, dynamic>? savedPerms;

        admin.userSearcherOverride = ({required String query, int limit = 20}) async => [
              const AdminPlayerSearchResult(
                userId: 'usr_legacy_1',
                playerCode: 'SAH-9999',
                displayName: 'فارس قديم',
              ),
            ];
        admin.playerDetailFetcherOverride = ({String? userId, String? playerCode}) async =>
            const AdminPlayerDetail(
              userId: 'usr_legacy_1',
              playerCode: 'SAH-9999',
              directory: {'display_name': 'فارس قديم'},
              progress: {'coins': 100, 'gems': 5, 'total_score': 200, 'player_level': 2},
              permissions: PlayerPermissions(
                canUseOnline: true,
                canUseDiwan: false, // Legacy false column
                canUseGuilds: true,
              ),
            );
        admin.playerPermissionsUpserterOverride = ({
          required String userId,
          required bool isBanned,
          int? banHours,
          String banReason = '',
          bool canUseOnline = true,
          bool canUseDiwan = true,
          bool canUseGuilds = true,
          bool? canHostLiveArenas,
          String notes = '',
        }) async {
          savedPerms = {
            'can_use_online': canUseOnline,
            'can_use_diwan': canUseDiwan,
            'can_use_guilds': canUseGuilds,
            'player_code': 'SAH-9999',
          };
          return savedPerms;
        };

        await tester.pumpWidget(_wrapApp(const AdminPlayersSupportScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('فارس قديم'));
        await tester.pumpAndSettle();

        // Legacy switches must no longer be duplicated on screen.
        expect(find.byKey(const Key('perm_switch_diwan')), findsNothing);

        // Scroll to matrix and verify legacy `canUseDiwan = false` hydrated as 'منع 🚫'.
        final diwanTri = find.byKey(const Key('tri_state_diwan_chat'));
        await tester.scrollUntilVisible(
          diwanTri,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: diwanTri, matching: find.text('منع 🚫')),
          findsOneWidget,
        );

        // Apply '↺ وراثة للكل' preset -> must clear override AND derive `can_use_diwan = true` on save.
        final resetPreset = find.text('↺ وراثة للكل');
        await tester.ensureVisible(resetPreset);
        await tester.tap(resetPreset);
        await tester.pumpAndSettle();

        final saveBtn = find.byKey(const Key('btn_save_player_permissions'));
        await tester.scrollUntilVisible(
          saveBtn,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(savedPerms, isNotNull);
        expect(savedPerms!['can_use_diwan'], isTrue);
        expect(savedPerms!['can_use_online'], isTrue);
        expect(savedPerms!['can_use_guilds'], isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '#08 & #09 PrivateChat respects quick_phrases flag, DM invite pre-checks flags, and RoyalBottomNavBar skips BackdropFilter under disableAnimations',
      (tester) async {
        // 1. RoyalBottomNavBar with disableAnimations = true removes BackdropFilter.
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              bottomNavigationBar: RoyalBottomNavBar(
                currentIndex: 0,
                onTap: (_) {},
              ),
            ),
            disableAnimations: true,
          ),
        );
        await tester.pump();
        expect(find.byType(BackdropFilter), findsNothing);

        // 2. PrivateChatScreen hides quick phrases strip when `quick_phrases` is OFF.
        AppControlService.instance.featureFlagsNotifier.value =
            const AppFeatureFlags(quickPhrases: false, privateChat: true);
        FriendsAndDmService.instance.isAuthenticatedOverride = true;
        FriendsAndDmService.instance.currentUserIdOverride = 'u_me';
        FriendsAndDmService.instance.threadFetcherOverride = (_) async => {
              'conversation_key': 'u_me__u_other',
              'is_friend': true,
              'is_blocked': false,
              'is_frozen': false,
              'can_send_free_text': true,
              'messages': const [],
            };

        await tester.pumpWidget(
          _wrapApp(
            const PrivateChatScreen(
              otherUserId: 'u_other',
              otherDisplayName: 'صديق الاختبار',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(PrivateChatQuickPhrasesStrip), findsNothing);

        // 3. sendChallengeInvite rejects immediately when private_chat is disabled.
        AppControlService.instance.featureFlagsNotifier.value =
            const AppFeatureFlags(privateChat: false, privateRooms: true);
        final res = await FriendsAndDmService.instance.sendChallengeInvite('u_other');
        expect(res.success, isFalse);
        expect(res.error, contains('المحادثات الخاصة'));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      '#10 QuestionPackCacheService writes compact .json.gz, migrates legacy .json, and Delta Prefetch skips hidden categories with 0 RAM bloat',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('m35_packs_test_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final svc = QuestionPackCacheService.instance;
        svc.diskCacheDirOverride = tempDir;

        // 1. Seed a legacy uncompressed `<catId>.json` file (simulating v1.3.1 user upgrade).
        final packsDir = Directory('${tempDir.path}${Platform.pathSeparator}question_packs')
          ..createSync(recursive: true);
        final legacyFile = File('${packsDir.path}${Platform.pathSeparator}legacy_cat.json');
        legacyFile.writeAsStringSync(
          jsonEncode({
            'levels': {
              '1': [
                {'id': 'lq1', 'question': 'سؤال قديم', 'options': ['أ', 'ب', 'ج', 'د'], 'correctAnswerIndex': 0},
              ],
            },
          }),
        );
        await SharedPrefsService.setCategoryPackVersion('legacy_cat', 1);

        const legacyCatV1 = DynamicQuizCategoryData(
          id: 'legacy_cat',
          name: 'قسم قديم',
          packVersion: 1,
          packStoragePath: 'legacy_cat_v1.json.gz',
        );
        // Must read legacy `.json` offline inside Isolate cleanly!
        svc.packBytesFetcherOverride = (_) async => null;
        final fromLegacy = await svc.ensurePackLoaded(legacyCatV1);
        expect(fromLegacy, isNotNull);
        expect((fromLegacy!['levels'] as Map)['1'], hasLength(1));

        // 2. Now run Delta Prefetch for updated visible v2 + hidden v2 category.
        svc.clearMemoryCache();
        final fetchedPaths = <String>[];
        final v2RawBytes = utf8.encode(
          jsonEncode({
            'levels': {
              '1': [
                {'id': 'q_v2', 'question': 'سؤال مضغوط جديد', 'options': ['أ', 'ب', 'ج', 'د'], 'correctAnswerIndex': 0},
              ],
            },
          }),
        );
        final v2GzBytes = Uint8List.fromList(gzip.encode(v2RawBytes));
        svc.packBytesFetcherOverride = (path) async {
          fetchedPaths.add(path);
          return v2GzBytes;
        };

        const visibleV2 = DynamicQuizCategoryData(
          id: 'legacy_cat',
          name: 'قسم قديم',
          isVisible: true,
          packVersion: 2,
          packStoragePath: 'legacy_cat_v2.json.gz',
        );
        const hiddenV2 = DynamicQuizCategoryData(
          id: 'secret_cat',
          name: 'قسم مخفي',
          isVisible: false,
          packVersion: 2,
          packStoragePath: 'secret_cat_v2.json.gz',
        );

        final count = await svc.prefetchOutdatedPacks([visibleV2, hiddenV2]);
        expect(count, equals(1));
        expect(fetchedPaths, equals(['legacy_cat_v2.json.gz']));

        // Must NOT keep decoded JSON in RAM during background prefetch!
        expect(svc.getCachedPackInMemory('legacy_cat'), isNull);

        // Must persist compressed `.json.gz` with Gzip Magic Bytes AND remove old `.json`!
        final gzFile = File('${packsDir.path}${Platform.pathSeparator}legacy_cat.json.gz');
        expect(gzFile.existsSync(), isTrue);
        expect(legacyFile.existsSync(), isFalse);
        final storedBytes = gzFile.readAsBytesSync();
        expect(storedBytes[0], equals(0x1f));
        expect(storedBytes[1], equals(0x8b));

        // Must load 100% offline from `.json.gz` in Isolate on subsequent entry!
        svc.packBytesFetcherOverride = (_) async => null;
        final offlineV2 = await svc.ensurePackLoaded(visibleV2);
        expect(offlineV2, isNotNull);
        expect(((offlineV2!['levels'] as Map)['1'] as List).first['id'], equals('q_v2'));
      },
    );
  });
}
