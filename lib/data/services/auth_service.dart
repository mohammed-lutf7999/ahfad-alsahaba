import '../local/shared_prefs_service.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/supabase_config.dart';
import '../../core/startup_bootstrap.dart';
import 'profile_service.dart';
import 'multiplayer_service.dart';
import 'conquest/conquest_campaign_service.dart';
import 'chat_service.dart';
import 'daily_challenge_service.dart';
import 'friends_and_dm_service.dart';
import 'puzzle_oasis_service.dart';

/// Result of an authentication operation.
class AuthResult {
  final bool success;
  final String? errorMessage;
  final User? user;
  final bool shouldNavigateToSetup;

  AuthResult._({
    required this.success, 
    this.errorMessage, 
    this.user,
    this.shouldNavigateToSetup = false,
  });

  factory AuthResult.success(User user) => AuthResult._(success: true, user: user);
  factory AuthResult.error(String message) => AuthResult._(success: false, errorMessage: message);
  factory AuthResult.signedOut() => AuthResult._(success: true, shouldNavigateToSetup: true);
}

/// Service for handling authentication with Google and Supabase.
/// Extends ChangeNotifier to notify UI of auth state changes.
class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  
  AuthService._internal() {
    bindAuthStateListenerIfReady();
  }

  StreamSubscription<AuthState>? _authSubscription;

  SupabaseClient? get _supabase {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Attaches the auth state listener once Supabase has finished initializing.
  void bindAuthStateListenerIfReady() {
    if (_authSubscription != null) return;
    final client = _supabase;
    if (client == null) return;

    _authSubscription = client.auth.onAuthStateChange.listen((data) {
      debugPrint('Auth state changed: ${data.event}');
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authSubscription = null;
    super.dispose();
  }

  /// Current authenticated user (null-safe if Supabase isn't initialized yet)
  User? get currentUser => _supabase?.auth.currentUser;

  /// Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  /// Stream of auth state changes
  Stream<AuthState> get authStateChanges =>
      _supabase?.auth.onAuthStateChange ?? const Stream<AuthState>.empty();




  /// Sign in with Google
  Future<AuthResult> signInWithGoogle() async {
    try {
      // Initialize Google Sign-In with Web Client ID
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: SupabaseConfig.googleWebClientId,
      );

      // Sign out first to ensure account picker shows
      await googleSignIn.signOut();

      // Trigger the sign-in flow
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      
      if (googleUser == null) {
        return AuthResult.error('تم إلغاء تسجيل الدخول');
      }

      // Get authentication details
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      
      final String? accessToken = googleAuth.accessToken;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        return AuthResult.error('فشل في استرجاع معلومات المصادقة');
      }

      await StartupBootstrap.ensureSupabaseReady();
      final client = _supabase;
      if (client == null) {
        return AuthResult.error('تعذر تهيئة خدمة المصادقة. تحقق من الاتصال بالإنترنت.');
      }

      // Sign in to Supabase with the Google ID token (with timeout)
      final AuthResponse response = await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      ).timeout(const Duration(seconds: 20), onTimeout: () {
        throw AuthException('انتهت مهلة الاتصال بالخادم. تحقق من الإنترنت.');
      });

      if (response.user == null) {
        return AuthResult.error('فشل في تسجيل الدخول');
      }

      // Create or load user-specific profile
      final displayName = response.user!.userMetadata?['full_name'] ?? 
                         response.user!.userMetadata?['name'] ?? 
                         'لاعب';
      
      await ProfileService.instance.createOrLoadProfileForUser(
        userId: response.user!.id,
        displayName: displayName,
      );

      // Notify listeners immediately so UI updates
      notifyListeners();

      // Perform background tasks (Sync & Email) without blocking UI
      // We don't await these for the return, but we catch errors specifically
      Future.wait([
        syncProfileToCloud().catchError((e) => debugPrint('Background sync error: $e')),
        _sendWelcomeEmail(response.user!).catchError((e) => debugPrint('Background email error: $e')),
      ]);

      return AuthResult.success(response.user!);
    } on PlatformException catch (e) {
      debugPrint('PlatformException: ${e.code} - ${e.message}');
      if (e.code == 'channel-error') {
        return AuthResult.error('خطأ في الاتصال. يرجى التأكد من إعدادات Google Services وتشغيل VPN إذا لزم الأمر');
      }
      return AuthResult.error('خطأ في المنصة: ${e.message}');
    } on SocketException {
      return AuthResult.error('لا يوجد اتصال بالإنترنت. تحقق من الشبكة');
    } on AuthException catch (e) {
      return AuthResult.error('خطأ في المصادقة: ${e.message}');
    } on TimeoutException {
      return AuthResult.error('انتهت مهلة الاتصال. الانترنت بطيء');
    } catch (e) {
      debugPrint('Unknown error: $e');
      if (e.toString().contains('SocketException') || e.toString().contains('connection abort')) {
        return AuthResult.error('فشل الاتصال بالخادم. تحقق من الإنترنت');
      }
      return AuthResult.error('حدث خطأ غير متوقع');
    }
  }

  /// Sync local profile to Supabase leaderboard - PUBLIC method
  Future<void> syncProfileToCloud() async {
    final user = currentUser;
    if (user == null) return;

    try {
      // Get active local profile
      final activeProfile = ProfileService.instance.activeProfile;

      final String displayName = activeProfile?.name ??
          user.userMetadata?['full_name'] ??
          user.userMetadata?['name'] ??
          'لاعب';

      final int score = activeProfile?.totalScore ?? 0;

      await StartupBootstrap.ensureSupabaseReady();
      final client = _supabase;
      if (client == null) return;

      try {
        await client.rpc(
          'sync_leaderboard_score_v2',
          params: {
            'p_score': score,
            'p_display_name': displayName,
            'p_equipped_frame': activeProfile?.equippedFrame,
          },
        ).timeout(const Duration(seconds: 8));
        debugPrint(
          'Profile synced to cloud via RPC: $displayName, score: $score',
        );
        return;
      } on PostgrestException catch (rpcErr) {
        if (rpcErr.code != 'PGRST202' &&
            !rpcErr.message.contains('sync_leaderboard_score_v2')) {
          rethrow;
        }
      }

      // Pre-034 legacy fallback
      final existing = await client
          .from('leaderboard')
          .select('id, score')
          .eq('user_id', user.id)
          .maybeSingle();

      if (existing != null) {
        final currentScore = existing['score'] as int? ?? 0;
        await client
            .from('leaderboard')
            .update({
              'display_name': displayName,
              'avatar_url': user.userMetadata?['avatar_url'],
              'score': score > currentScore ? score : currentScore,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('user_id', user.id);
      } else {
        await client.from('leaderboard').insert({
          'user_id': user.id,
          'display_name': displayName,
          'email': user.email,
          'avatar_url': user.userMetadata?['avatar_url'],
          'score': score,
          'country_code': 'XX',
        });
      }

      debugPrint('Profile synced to cloud: $displayName, score: $score');
    } catch (e) {
      debugPrint('Failed to sync profile: $e');
    }
  }

  /// Update user score in leaderboard - call after game completion
  Future<bool> updateScoreToCloud(int newScore) async {
    try {
      final user = currentUser;
      if (user == null) return false;

      final activeProfile = ProfileService.instance.activeProfile;
      await StartupBootstrap.ensureSupabaseReady();
      final client = _supabase;
      if (client == null) return false;

      try {
        await client.rpc(
          'sync_leaderboard_score_v2',
          params: {
            'p_score': newScore,
            'p_display_name': activeProfile?.name ?? userDisplayName,
            'p_equipped_frame': activeProfile?.equippedFrame,
          },
        ).timeout(const Duration(seconds: 8));
        debugPrint('Score updated to cloud via RPC: $newScore');
        return true;
      } on PostgrestException catch (rpcErr) {
        if (rpcErr.code != 'PGRST202' &&
            !rpcErr.message.contains('sync_leaderboard_score_v2')) {
          rethrow;
        }
      }

      // Pre-034 legacy fallback
      final existing = await client
          .from('leaderboard')
          .select('score')
          .eq('user_id', user.id)
          .maybeSingle();

      final cloudScore = existing?['score'] as int? ?? 0;
      final finalScore = newScore > cloudScore ? newScore : cloudScore;

      await client
          .from('leaderboard')
          .upsert({
            'user_id': user.id,
            'display_name': activeProfile?.name ?? userDisplayName,
            'email': user.email,
            'avatar_url': user.userMetadata?['avatar_url'],
            'score': finalScore,
            'updated_at': DateTime.now().toIso8601String(),
          }, onConflict: 'user_id');

      debugPrint('Score updated to cloud: $finalScore');
      return true;
    } catch (e) {
      debugPrint('Failed to update score: $e');
      return false;
    }
  }

  /// Send welcome email via Edge Function
  Future<void> _sendWelcomeEmail(User user) async {
    try {
      final client = _supabase;
      if (client == null) return;
      await client.functions.invoke(
        'welcome-email',
        body: {
          'email': user.email,
          'name': user.userMetadata?['full_name'] ?? user.userMetadata?['name'] ?? 'عزيزي',
        },
      );
    } catch (e) {
      // Silently fail - welcome email is not critical
      debugPrint('Failed to send welcome email: $e');
    }
  }

  /// Sign out and clear local profile data
  /// IMPORTANT: Syncs data to cloud BEFORE clearing local storage
  /// Returns AuthResult with shouldNavigateToSetup = true
  Future<AuthResult> signOut() async {
    try {
      // CRITICAL: Sync and then clear local profile data
      // This ensures data is saved to cloud before sign-out
      // CRITICAL: Remove user from matchmaking queue and stop heartbeats before signing out
      try {
        await MultiplayerService.instance.cancelMatchmaking();
        MultiplayerService.instance.dispose();
      } catch (e) {
        debugPrint('Multiplayer cleanup on sign-out error: $e');
      }

      await FriendsAndDmService.instance.clearLocalState();
      await ChatService.instance.clearLocalState();
      await PuzzleOasisService.instance.clearLocalState(allProfiles: true);
      await ProfileService.instance.syncAndClearProfile();
      
      // Sign out from Google
      final GoogleSignIn googleSignIn = GoogleSignIn();
      await googleSignIn.signOut();
      
      // Sign out from Supabase
      await _supabase?.auth.signOut();
      
      // Notify listeners
      notifyListeners();
      
      return AuthResult.signedOut();
    } catch (e) {
      debugPrint('Sign out error: $e');
      return AuthResult.error('حدث خطأ أثناء تسجيل الخروج');
    }
  }

  /// Get user display name (prefer local profile, fallback to Google name)
  String get userDisplayName {
    // Prefer local profile name
    final activeProfile = ProfileService.instance.activeProfile;
    if (activeProfile != null && activeProfile.name.isNotEmpty) {
      return activeProfile.name;
    }
    
    // Fallback to Google metadata
    final metadata = currentUser?.userMetadata;
    if (metadata != null) {
      final googleName = metadata['full_name'] ?? metadata['name'];
      if (googleName != null && googleName.toString().isNotEmpty) {
        return googleName.toString();
      }
    }
    
    return 'مستخدم';
  }

  /// Get user email
  String? get userEmail => currentUser?.email;

  /// Get user avatar URL from Google
  String? get userAvatarUrl => currentUser?.userMetadata?['avatar_url'];

  /// Delete user account and associated cloud data (Google Play Policy Compliance)
  Future<bool> deleteAccountAndData() async {
    try {
      await StartupBootstrap.ensureSupabaseReady();
      final client = _supabase;
      final user = currentUser;
      if (user != null && client != null) {
        try {
          await client.from('user_progress').delete().eq('user_id', user.id);
        } catch (e) {
          debugPrint('Delete user_progress error: $e');
        }
        try {
          await client.from('leaderboard').delete().eq('user_id', user.id);
        } catch (e) {
          debugPrint('Delete leaderboard error: $e');
        }
        try {
          await client.from('matchmaking_queue').delete().eq('user_id', user.id);
        } catch (e) {
          debugPrint('Delete matchmaking_queue error: $e');
        }
        try {
          await ConquestCampaignService.instance.deleteCloudProgress();
        } catch (e) {
          debugPrint('Delete conquest_campaign_progress error: $e');
        }
        try {
          await PuzzleOasisService.instance.deleteCloudProgress();
        } catch (e) {
          debugPrint('Delete puzzle_oasis_progress error: $e');
        }
        try {
          await client.rpc('delete_own_social_data').timeout(
                const Duration(seconds: 8),
              );
        } catch (e) {
          debugPrint('Delete own social data error: $e');
        }
      }

      await SharedPrefsService.resetAllProgress();
      await ConquestCampaignService.instance.clearLocalState(
        removeAllStoredKeys: true,
      );
      await DailyChallengeService.instance.clearLocalState();
      await FriendsAndDmService.instance.clearLocalState();
      await ChatService.instance.clearLocalState();
      await PuzzleOasisService.instance.clearLocalState(allProfiles: true);
      await ProfileService.instance.clearAllProfiles();

      try {
        final GoogleSignIn googleSignIn = GoogleSignIn();
        await googleSignIn.signOut();
      } catch (e) {
        debugPrint('GoogleSignIn signOut error during deleteAccount: $e');
      }
      try {
        await client?.auth.signOut();
      } catch (e) {
        debugPrint('Supabase auth signOut error during deleteAccount: $e');
      }

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Delete account error: $e');
      return false;
    }
  }
}
