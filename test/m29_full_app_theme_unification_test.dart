import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/size_config.dart';
import 'package:ahfad_alsahaba/core/theme/app_custom_theme.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/leaderboard_model.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/profile_service.dart';
import 'package:ahfad_alsahaba/ui/screens/achievements_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/campaign/conquest_map_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/global_ranking_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/home/widgets/home_speed_dial.dart';
import 'package:ahfad_alsahaba/ui/screens/home/widgets/home_start_button.dart';
import 'package:ahfad_alsahaba/ui/screens/library_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/challenge_menu_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/create_challenge_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/multiplayer/waiting_room_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/onboarding_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/profile_setup_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/ranking/rank_card.dart';
import 'package:ahfad_alsahaba/ui/screens/settings_screen.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';

void _setCompactPortrait(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  tester.view.padding = const FakeViewPadding(top: 144, bottom: 144);
  tester.view.viewPadding = const FakeViewPadding(top: 144, bottom: 144);
  addTearDown(() {
    tester.view.resetPadding();
    tester.view.resetViewPadding();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'sound_enabled': false,
      'vibration_enabled': false,
      'onboarding_seen': true,
      'has_seen_tutorial': true,
    });
    await SharedPrefsService.init(forceReload: true);
    final profile = PlayerProfile(
      id: 'm29_theme_tester',
      name: 'فارس الثيمات',
      coins: 500,
      totalScore: 1200,
    );
    await SharedPrefsService.saveProfilesJson(
      PlayerProfile.profilesToJson([profile]),
    );
    await SharedPrefsService.setActiveProfileId(profile.id);
    await ProfileService.instance.init();
  });

  group('M29: Full-App Theme Unification & WCAG Contrast Math', () {
    test(
      'All 4 built-in themes + bright & dark CMS dynamic themes satisfy WCAG AA (onAccent >= 4.5) and AAA (readingSurface >= 7.0)',
      () {
        const dynamicDarkCmsTheme = AppCustomTheme(
          themeId: 'cms_midnight_cobalt',
          themeName: 'كحلي السماء الديناميكي',
          themeSubtitle: 'ثيم سحابي بلون بارز داكن',
          deepBackground: Color(0xFF040914),
          surfaceCard: Color(0xFF0F1D3A),
          sovereignAccent: Color(0xFF1E3A8A),
          secondaryAccent: Color(0xFF3B82F6),
        );

        const dynamicBrightCmsTheme = AppCustomTheme(
          themeId: 'cms_sunburst_saffron',
          themeName: 'زعفران الشمس الديناميكي',
          themeSubtitle: 'ثيم سحابي بلون بارز ساطع',
          deepBackground: Color(0xFF161105),
          surfaceCard: Color(0xFF30240A),
          sovereignAccent: Color(0xFFFDE047),
          secondaryAccent: Color(0xFFFACC15),
        );

        final themesToVerify = <AppCustomTheme>[
          ...AppCustomTheme.allThemes,
          dynamicDarkCmsTheme,
          dynamicBrightCmsTheme,
        ];

        for (final theme in themesToVerify) {
          final onAccentRatio = AppCustomTheme.contrastRatio(
            theme.onAccent,
            theme.sovereignAccent,
          );
          expect(
            onAccentRatio,
            greaterThanOrEqualTo(4.5),
            reason:
                '${theme.themeId}: onAccent contrast ($onAccentRatio) must meet WCAG AA >= 4.5',
          );

          final readingRatio = AppCustomTheme.contrastRatio(
            theme.readingText,
            theme.readingSurface,
          );
          expect(
            readingRatio,
            greaterThanOrEqualTo(7.0),
            reason:
                '${theme.themeId}: readingText/readingSurface contrast ($readingRatio) must meet WCAG AAA >= 7.0',
          );

          final themeData = AppTheme.getThemeFor(theme);
          expect(themeData.snackBarTheme.backgroundColor, theme.surfaceCard);
          expect(themeData.snackBarTheme.contentTextStyle?.color, theme.textLight);
          expect(
            AppCustomTheme.contrastRatio(theme.textLight, theme.surfaceCard),
            greaterThanOrEqualTo(4.5),
            reason: '${theme.themeId}: SnackBar text/surface contrast must meet >= 4.5',
          );
          expect(themeData.dialogTheme.backgroundColor, theme.surfaceCard);
          expect(themeData.bottomSheetTheme.backgroundColor, theme.surfaceCard);
        }

        // Verify dark accent picks white ink & bright accent picks dark ink
        expect(dynamicDarkCmsTheme.onAccent, const Color(0xFFFFFFFF));
        expect(dynamicBrightCmsTheme.onAccent, const Color(0xFF0B0E14));
      },
    );

    testWidgets(
      'Classic, Conquest, and Multiplayer screens dynamically adopt switched AppCustomTheme on 360x800dp RTL with zero overflow',
      (WidgetTester tester) async {
        _setCompactPortrait(tester);

        final screenCases = <({
          String name,
          AppCustomTheme theme,
          Widget screen,
        })>[
          (
            name: 'SettingsScreen (emerald_banner)',
            theme: AppCustomTheme.emeraldBanner,
            screen: const SettingsScreen(),
          ),
          (
            name: 'LibraryScreen (yarmouk_carnelian)',
            theme: AppCustomTheme.yarmoukCarnelian,
            screen: const LibraryScreen(),
          ),
          (
            name: 'AchievementsScreen (badr_meteors)',
            theme: AppCustomTheme.badrMeteors,
            screen: const AchievementsScreen(),
          ),
          (
            name: 'GlobalRankingScreen (emerald_banner)',
            theme: AppCustomTheme.emeraldBanner,
            screen: const GlobalRankingScreen(),
          ),
          (
            name: 'OnboardingScreen (badr_meteors)',
            theme: AppCustomTheme.badrMeteors,
            screen: const OnboardingScreen(),
          ),
          (
            name: 'ConquestMapScreen (yarmouk_carnelian)',
            theme: AppCustomTheme.yarmoukCarnelian,
            screen: const ConquestMapScreen(),
          ),
          (
            name: 'ChallengeMenuScreen (emerald_banner)',
            theme: AppCustomTheme.emeraldBanner,
            screen: const ChallengeMenuScreen(),
          ),
          (
            name: 'CreateChallengeScreen (badr_meteors)',
            theme: AppCustomTheme.badrMeteors,
            screen: const CreateChallengeScreen(),
          ),
          (
            name: 'WaitingRoomScreen (yarmouk_carnelian)',
            theme: AppCustomTheme.yarmoukCarnelian,
            screen: const WaitingRoomScreen(),
          ),
        ];

        for (final entry in screenCases) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.getThemeFor(entry.theme),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: entry.screen,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 250));

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
          expect(
            scaffold.backgroundColor,
            entry.theme.deepBackground,
            reason:
                '${entry.name} Scaffold.backgroundColor must match ${entry.theme.themeId}.deepBackground',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.name} threw an exception under ${entry.theme.themeId}',
          );

          // Unmount cleanly so repeating AnimationControllers dispose before next screen
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        }
      },
    );

    testWidgets(
      'Forensic Theme Checks: ProfileSetupScreen dark themed card, GlobalRankCard themed surface, HomeSpeedDial CMS contrast, and HomeStartButton guest exemption',
      (WidgetTester tester) async {
        _setCompactPortrait(tester);
        const darkCmsTheme = AppCustomTheme(
          themeId: 'cms_midnight_cobalt',
          themeName: 'كحلي السماء الديناميكي',
          themeSubtitle: 'ثيم سحابي بلون بارز داكن',
          deepBackground: Color(0xFF040914),
          surfaceCard: Color(0xFF0F1D3A),
          sovereignAccent: Color(0xFF1E3A8A),
          secondaryAccent: Color(0xFF3B82F6),
        );

        // 1. ProfileSetupScreen form card MUST use customTheme.surfaceCard (NOT bright white AppTheme.cardGradient!)
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.emeraldBanner),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ProfileSetupScreen(isFirstTime: true),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        final formCard = tester.widget<Container>(
          find.byKey(const ValueKey('profile_setup_form_card')),
        );
        final formDeco = formCard.decoration as BoxDecoration;
        expect(formDeco.gradient, isNull);
        expect(
          formDeco.color,
          AppCustomTheme.emeraldBanner.surfaceCard.withValues(alpha: 0.90),
        );
        expect(
          AppCustomTheme.contrastRatio(
            AppCustomTheme.emeraldBanner.sovereignAccent,
            AppCustomTheme.emeraldBanner.surfaceCard,
          ),
          greaterThanOrEqualTo(4.5),
        );

        // 2. GlobalRankCard adopts active theme's surfaceCard (not hardcoded #1A1A1A)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.yarmoukCarnelian),
            home: const Scaffold(
              body: GlobalRankCard(
                index: 4,
                entry: RankEntry(
                  name: 'فارس اليرموك',
                  score: 1800,
                  rank: 5,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final rankContainer = tester.widget<Container>(
          find.descendant(
            of: find.byType(GlobalRankCard),
            matching: find.byType(Container),
          ).first,
        );
        final rankDeco = rankContainer.decoration as BoxDecoration;
        expect(
          rankDeco.color,
          AppCustomTheme.yarmoukCarnelian.surfaceCard.withValues(alpha: 0.85),
        );

        // 3. HomeSpeedDial under dark CMS accent uses sovereignAccent (NOT #FFD700 with white icon!)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(darkCmsTheme),
            home: Scaffold(
              body: HomeSpeedDial(onRefresh: () {}),
            ),
          ),
        );
        await tester.pump();
        final speedDial = tester.widget<SpeedDial>(find.byType(SpeedDial));
        final empireChild = speedDial.children[2];
        expect(empireChild.backgroundColor, darkCmsTheme.sovereignAccent);
        expect(
          AppCustomTheme.contrastRatio(
            darkCmsTheme.onAccent,
            empireChild.backgroundColor!,
          ),
          greaterThanOrEqualTo(4.5),
        );

        // 4. HomeStartButton exempts guest players (!isLoggedIn) from logged-in account restrictions
        await tester.pumpWidget(const SizedBox.shrink());
        final prevFlags = AppControlService.instance.featureFlagsNotifier.value;
        final prevPerms = AppControlService.instance.playerPermissionsNotifier.value;
        addTearDown(() {
          AppControlService.instance.featureFlagsNotifier.value = prevFlags;
          AppControlService.instance.playerPermissionsNotifier.value = prevPerms;
        });
        AppControlService.instance.featureFlagsNotifier.value =
            const AppFeatureFlags(onlineMultiplayer: true);
        AppControlService.instance.playerPermissionsNotifier.value =
            const PlayerPermissions(canUseOnline: false);

        var onlineTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.getThemeFor(AppCustomTheme.badrMeteors),
            home: Builder(
              builder: (context) {
                SizeConfig().init(context);
                return Scaffold(
                  body: HomeStartButton(
                    onTap: () {},
                    onConquestMapTap: () {},
                    onOnlineBattleTap: () => onlineTapped = true,
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byKey(const ValueKey('home_online_live_dot')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('home_online_battle_btn')));
        expect(onlineTapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
