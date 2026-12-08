import 'package:flutter/material.dart';
import '../ui/screens/splash_screen.dart';
import '../ui/screens/onboarding_screen.dart'; 
import '../ui/screens/home_screen.dart';
import '../ui/screens/categories_screen.dart';
import '../ui/screens/levels_screen.dart';
import '../ui/screens/quiz_screen.dart';
import '../ui/screens/result_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/profile_setup_screen.dart';
import '../ui/screens/profile_selector_screen.dart';
import '../ui/screens/achievements_screen.dart';
import '../ui/screens/library_screen.dart';
import '../ui/screens/dynamic_event_detail_screen.dart';
import '../ui/screens/multiplayer/challenge_menu_screen.dart';
import '../ui/screens/multiplayer/private_room_hub_screen.dart';
import '../ui/screens/glory/glory_road_screen.dart';
import '../ui/screens/store/knights_store_screen.dart';
import '../ui/screens/royal_inbox_screen.dart';
import '../ui/screens/guilds/guild_dashboard_screen.dart';
import '../ui/screens/live_arena/student_participant_screen.dart';
import '../ui/screens/campaign/conquest_map_screen.dart';
import '../ui/screens/campaign/grand_islamic_atlas_screen.dart';
import '../ui/screens/daily/daily_challenge_hub_screen.dart';
import '../ui/screens/social/friends_hub_screen.dart';
import '../ui/screens/puzzles/puzzle_oasis_hub_screen.dart';
import '../data/models/app_control_models.dart';
import '../data/models/player_profile_model.dart';
import '../data/services/progression_service.dart';

class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String categories = '/categories';
  static const String levels = '/levels';
  static const String quiz = '/quiz';
  static const String result = '/result';
  static const String settings = '/settings';
  static const String profileSetup = '/profile-setup';
  static const String profileSelector = '/profile-selector';
  static const String achievements = '/achievements';
  static const String library = '/library';
  static const String dynamicEvent = '/dynamic-event';
  static const String challenge = '/challenge';
  static const String privateRoomHub = '/private-room-hub';
  static const String gloryRoad = '/glory-road';
  static const String knightsStore = '/knights-store';
  static const String royalInbox = '/inbox';
  static const String guilds = '/guilds';
  static const String liveArena = '/live-arena';
  static const String conquestMap = '/conquest-map';
  static const String grandAtlas = '/grand-atlas';
  static const String dailyChallenge = '/daily-challenge';
  static const String friendsHub = '/friends-hub';
  static const String puzzleOasis = '/puzzle-oasis';

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return _fadeRoute(const SplashScreen(), settings);
      case onboarding:
        return _fadeRoute(const OnboardingScreen(), settings);
      case home:
        return _fadeRoute(const HomeScreen(), settings);
      case categories:
        return _slideRoute(const CategoriesScreen(), settings);
      case levels:
        final args = settings.arguments;
        if (args is! Map<String, dynamic> || args['categoryId'] == null) {
          return _slideRoute(const CategoriesScreen(), settings);
        }
        return _slideRoute(
          LevelsScreen(
            categoryId: args['categoryId'],
          ),
          settings,
        );
      case quiz:
        final args = settings.arguments;
        if (args is! Map<String, dynamic> ||
            args['categoryId'] == null ||
            args['levelId'] == null) {
          return _slideRoute(const CategoriesScreen(), settings);
        }
        return _slideRoute(
          QuizScreen(
            categoryId: args['categoryId'],
            levelId: args['levelId'],
            levelNumber: args['levelNumber'],
          ),
          settings,
        );
      case result:
        final args = settings.arguments;
        if (args is! Map<String, dynamic>) {
          return _fadeRoute(const HomeScreen(), settings);
        }
        return _fadeRoute(
          ResultScreen(
            correctAnswers: args['correctAnswers'],
            totalQuestions: args['totalQuestions'],
            totalScore: args['totalScore'],
            categoryId: args['categoryId'],
            levelId: args['levelId'],
            levelNumber: args['levelNumber'] as int?,
            userAnswers: args['userAnswers'],
            preProgressionSnapshot: args['preSnapshot'] as ProgressionSnapshot?,
          ),
          settings,
        );
      case AppRoutes.settings:
        return _slideRoute(const SettingsScreen(), settings);
      case profileSetup:
        final args = settings.arguments as Map<String, dynamic>?;
        PlayerProfile? existingProfile;
        bool isFirstTime = false;
        if (args != null) {
          existingProfile = args['existingProfile'] as PlayerProfile?;
          isFirstTime = args['isFirstTime'] as bool? ?? false;
        }
        return _fadeRoute(
          ProfileSetupScreen(
            existingProfile: existingProfile,
            isFirstTime: isFirstTime,
          ),
          settings,
        );
      case profileSelector:
        return _slideRoute(const ProfileSelectorScreen(), settings);
      case achievements:
        return _slideRoute(const AchievementsScreen(), settings);
      case library:
        return _slideRoute(const LibraryScreen(), settings);
      case dynamicEvent:
        final argEvent = settings.arguments;
        if (argEvent is AppDynamicEvent) {
          return _slideRoute(DynamicEventDetailScreen(event: argEvent), settings);
        }
        return _slideRoute(const HomeScreen(), settings);
      case challenge:
        return _slideRoute(const ChallengeMenuScreen(), settings);
      case privateRoomHub:
        return _slideRoute(const PrivateRoomHubScreen(), settings);
      case gloryRoad:
        return _slideRoute(const GloryRoadScreen(), settings);
      case knightsStore:
        return _slideRoute(const KnightsStoreScreen(), settings);
      case royalInbox:
        return _slideRoute(const RoyalInboxScreen(), settings);
      case guilds:
        return _slideRoute(const GuildDashboardScreen(), settings);
      case liveArena:
        return _slideRoute(const StudentParticipantScreen(), settings);
      case conquestMap:
        return _slideRoute(const ConquestMapScreen(), settings);
      case grandAtlas:
        return _slideRoute(
          const GrandIslamicAtlasScreen(returnChapterIdOnSelect: false),
          settings,
        );
      case dailyChallenge:
        return _slideRoute(const DailyChallengeHubScreen(), settings);
      case friendsHub:
        return _slideRoute(const FriendsHubScreen(), settings);
      case puzzleOasis:
        return _slideRoute(const PuzzleOasisHubScreen(), settings);
      default:
        final rawName = settings.name ?? '';
        if (rawName.toLowerCase().startsWith('sahaba://')) {
          return _fadeRoute(const SplashScreen(), settings);
        }
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: SafeArea(child: Center(child: Text('صفحة غير موجودة'))),
          ),
        );
    }
  }

  static PageRouteBuilder _fadeRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
      transitionDuration: const Duration(milliseconds: 300),
    );
  }

  static PageRouteBuilder _slideRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        var tween = Tween(
          begin: begin,
          end: end,
        ).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
      transitionDuration: const Duration(milliseconds: 300),
    );
  }
}
