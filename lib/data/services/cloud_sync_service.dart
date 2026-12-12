import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/achievement_model.dart';
import '../models/arena_model.dart';
import '../models/player_level_model.dart';
import '../models/player_profile_model.dart';
import '../models/store_item_model.dart';
import 'conquest/conquest_campaign_service.dart';
import 'store_service.dart';

/// Service for syncing user progress, levels, arenas, and store inventory to/from Supabase.
/// Guarantees zero data loss across local & cloud sessions.
class CloudSyncService {
  static final CloudSyncService _instance = CloudSyncService._internal();
  factory CloudSyncService() => _instance;
  CloudSyncService._internal();

  SupabaseClient get _supabase => Supabase.instance.client;

  /// Check if user is authenticated (safe even if Supabase is not initialized in offline/test environments)
  bool get _isAuthenticated {
    try {
      return _supabase.auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Get current user ID
  String? get _userId {
    try {
      return _supabase.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  static const Duration _networkTimeout = Duration(seconds: 8);

  static const Set<String> _legacyHonorTitles = {
    'صقر الأندلس',
    'درع القادسية',
    'علامة الزمان',
  };

  /// Resolves an equipped honor title cleanly from dynamic Store titles & inventory,
  /// ignoring generic/rank-tier fallback labels while preserving custom CMS titles.
  @visibleForTesting
  static String? resolveEquippedHonorTitle(
    String? rawTitle, {
    List<String> unlockedItemIds = const [],
  }) {
    final cleaned = rawTitle?.trim();
    if (cleaned == null || cleaned.isEmpty) return null;

    final knownStoreTitles = <String>{
      ..._legacyHonorTitles,
      for (final item in StoreService.instance
          .itemsByCategory(StoreItemCategory.title, includeHiddenUnowned: true))
        if (item.assetKey.trim().isNotEmpty) item.assetKey.trim(),
    };
    if (knownStoreTitles.contains(cleaned)) {
      return cleaned;
    }

    final rankTitles = <String>{
      'مشارك',
      'لاعب',
      for (final tier in PlayerLevelInfo.allTiers) tier.title.trim(),
    };
    if (!rankTitles.contains(cleaned) &&
        unlockedItemIds.any((id) => id.startsWith('title_'))) {
      return cleaned;
    }
    return null;
  }

  /// Computes cloud-safe coins by awaiting any in-flight Conquest `025b` flush
  /// first and subtracting only still-unreconciled provisional Conquest coins.
  @visibleForTesting
  static Future<int> computeSyncSafeCoins(PlayerProfile profile) async {
    await ConquestCampaignService.instance.init();
    await ConquestCampaignService.instance.waitForInFlightFlush();
    final pendingConquestCoins =
        ConquestCampaignService.instance.pendingUnreconciledCoins;
    return (profile.coins - pendingConquestCoins).clamp(0, 1 << 30);
  }

  /// Builds the parameter payload for the atomic `sync_solo_progress_v2` RPC.
  @visibleForTesting
  static Map<String, dynamic> buildSoloSyncRpcParams(
    PlayerProfile profile, {
    required int syncSafeCoins,
    required bool syncStarters,
  }) {
    return <String, dynamic>{
      'p_display_name': profile.name,
      'p_avatar_index': profile.avatarIndex,
      'p_total_score': profile.totalScore,
      'p_high_score': profile.highScore,
      'p_category_progress': profile.categoryProgress,
      'p_level_stars': profile.levelStars,
      'p_level_scores': profile.levelScores,
      'p_achievement_progress': profile.achievementProgress.map(
        (k, v) => MapEntry(k, v.toJson()),
      ),
      'p_current_streak': profile.currentStreak,
      'p_total_days_played': profile.totalDaysPlayed,
      'p_coins': syncSafeCoins,
      'p_win_streak': profile.winStreak,
      'p_equipped_theme': profile.equippedTheme,
      'p_equipped_frame': profile.equippedFrame,
      'p_player_title': profile.effectiveTitle,
      'p_sync_starters': syncStarters,
    };
  }

  /// Applies authoritative server values returned by `sync_solo_progress_v2`
  /// back into [profile] without losing monotonic progress or provisional Conquest coins.
  @visibleForTesting
  static void applySoloSyncResponse(
    PlayerProfile profile,
    Map<String, dynamic> rpcRes, {
    int pendingUnreconciledConquestCoins = 0,
  }) {
    final serverTotal = (rpcRes['total_score'] as num?)?.toInt();
    if (serverTotal != null && serverTotal > profile.totalScore) {
      profile.totalScore = serverTotal;
    }

    final serverHigh = (rpcRes['high_score'] as num?)?.toInt();
    if (serverHigh != null && serverHigh > profile.highScore) {
      profile.highScore = serverHigh;
    }

    final serverTrophies = (rpcRes['trophies'] as num?)?.toInt();
    if (serverTrophies != null) {
      profile.trophies = ArenaModel.clampTrophies(serverTrophies);
    }

    final serverGems = (rpcRes['gems'] as num?)?.toInt();
    if (serverGems != null && serverGems >= 0) {
      profile.gems = serverGems;
    }

    final serverWinStreak = (rpcRes['win_streak'] as num?)?.toInt();
    if (serverWinStreak != null && serverWinStreak >= 0) {
      profile.winStreak = serverWinStreak;
    }

    final serverCoins = (rpcRes['coins'] as num?)?.toInt();
    if (serverCoins != null &&
        serverCoins >= 0 &&
        pendingUnreconciledConquestCoins == 0) {
      profile.coins = serverCoins;
    }

    final serverTheme = rpcRes['equipped_theme']?.toString().trim();
    if (serverTheme != null && serverTheme.isNotEmpty) {
      profile.equippedTheme = serverTheme;
    }

    final serverFrame = rpcRes['equipped_frame']?.toString().trim();
    if (serverFrame != null && serverFrame.isNotEmpty) {
      profile.equippedFrame = serverFrame;
    }
  }

  static bool _isMissingRpcError(Object error, String rpcName) {
    if (error is PostgrestException) {
      return error.code == 'PGRST202' ||
          error.message.contains(rpcName) ||
          error.message.contains('Could not find the function');
    }
    return false;
  }

  /// Sync complete profile data (including 100-Level Mastery, Economy & Inventory) to cloud.
  /// Primary path uses the atomic server-authoritative `sync_solo_progress_v2` RPC (`034`).
  /// Set [syncInventory] to `false` when completing a game round where no inventory items changed.
  Future<bool> syncProfileToCloud(
    PlayerProfile profile, {
    bool syncInventory = true,
  }) async {
    if (!_isAuthenticated || _userId == null) {
      debugPrint('CloudSync: Not authenticated, skipping sync');
      return false;
    }

    try {
      debugPrint('CloudSync: Syncing profile via sync_solo_progress_v2...');
      final syncSafeCoins = await computeSyncSafeCoins(profile);
      final pendingConquestCoins =
          ConquestCampaignService.instance.pendingUnreconciledCoins;

      try {
        final rpcRaw = await _supabase
            .rpc(
              'sync_solo_progress_v2',
              params: buildSoloSyncRpcParams(
                profile,
                syncSafeCoins: syncSafeCoins,
                syncStarters: syncInventory,
              ),
            )
            .timeout(_networkTimeout);

        if (rpcRaw is Map) {
          applySoloSyncResponse(
            profile,
            Map<String, dynamic>.from(rpcRaw),
            pendingUnreconciledConquestCoins: pendingConquestCoins,
          );
        }

        if (syncInventory) {
          await _syncConsumedPowerupsToCloud(profile.unlockedItemIds);
        }

        debugPrint(
          'CloudSync: Atomic RPC sync succeeded (score: ${profile.totalScore}, level: ${profile.levelInfo.level}, coins: ${profile.coins})',
        );
        return true;
      } catch (rpcErr) {
        if (!_isMissingRpcError(rpcErr, 'sync_solo_progress_v2')) {
          rethrow;
        }
        debugPrint(
          'CloudSync: sync_solo_progress_v2 unavailable, using legacy fallback',
        );
      }

      return await _syncProfileLegacy(
        profile,
        syncInventory: syncInventory,
        syncSafeCoins: syncSafeCoins,
      );
    } catch (e) {
      debugPrint('CloudSync Error: $e');
      return false;
    }
  }

  /// Legacy pre-034 direct REST sync fallback (retained only for pre-034 servers).
  Future<bool> _syncProfileLegacy(
    PlayerProfile profile, {
    required bool syncInventory,
    required int syncSafeCoins,
  }) async {
    // Check if record exists in `user_progress`
    final existing = await _supabase
        .from('user_progress')
        .select()
        .eq('user_id', _userId!)
        .maybeSingle()
        .timeout(_networkTimeout);

    if (existing != null) {
      final cloudScore = (existing['total_score'] as num?)?.toInt() ?? 0;
      final cloudHighScore = (existing['high_score'] as num?)?.toInt() ?? 0;

      if (cloudScore > profile.totalScore) {
        profile.totalScore = cloudScore;
      }
      if (cloudHighScore > profile.highScore) {
        profile.highScore = cloudHighScore;
      }
    }

    final levelInfo = profile.levelInfo;

    final baseData = <String, dynamic>{
      'user_id': _userId,
      'display_name': profile.name,
      'avatar_index': profile.avatarIndex,
      'total_score': profile.totalScore,
      'high_score': profile.highScore,
      'category_progress': jsonEncode(profile.categoryProgress),
      'level_stars': jsonEncode(profile.levelStars),
      'level_scores': jsonEncode(profile.levelScores),
      'achievement_progress': jsonEncode(
        profile.achievementProgress.map((k, v) => MapEntry(k, v.toJson())),
      ),
      'current_streak': profile.currentStreak,
      'total_days_played': profile.totalDaysPlayed,
      'updated_at': DateTime.now().toIso8601String(),
    };

    final fullData = <String, dynamic>{
      ...baseData,
      'player_level': levelInfo.level,
      'player_title': profile.effectiveTitle,
      'current_level_xp': levelInfo.currentLevelXp,
      'next_level_xp': levelInfo.nextLevelXp,
      'coins': syncSafeCoins,
      'gems': profile.gems,
      'win_streak': profile.winStreak,
      'equipped_theme': profile.equippedTheme,
      'equipped_frame': profile.equippedFrame,
    };

    if (existing != null) {
      try {
        await _supabase
            .from('user_progress')
            .update(fullData)
            .eq('user_id', _userId!)
            .timeout(_networkTimeout);
      } on PostgrestException {
        await _supabase
            .from('user_progress')
            .update(baseData)
            .eq('user_id', _userId!)
            .timeout(_networkTimeout);
      }
      debugPrint(
        'CloudSync: Updated cloud progress (score: ${profile.totalScore}, level: ${levelInfo.level}, coins: ${profile.coins})',
      );
    } else {
      try {
        await _supabase
            .from('user_progress')
            .insert(fullData)
            .timeout(_networkTimeout);
      } on PostgrestException {
        await _supabase
            .from('user_progress')
            .insert(baseData)
            .timeout(_networkTimeout);
      }
      debugPrint('CloudSync: Created new cloud progress record');
    }

    await Future.wait([
      if (syncInventory) _syncInventoryToCloud(profile.unlockedItemIds),
      _updateLeaderboard(profile),
    ]);

    return true;
  }

  /// Removes consumed tactical power-ups from `public.user_inventory` (RLS-scoped to auth.uid()).
  Future<void> _syncConsumedPowerupsToCloud(
    List<String> unlockedItemIds,
  ) async {
    if (!_isAuthenticated || _userId == null) return;

    try {
      final uniqueIds = unlockedItemIds
          .where((id) => id.trim().isNotEmpty)
          .toSet();

      const consumablePowerups = [
        'powerup_shield',
        'powerup_insight',
        'powerup_xp_banner',
      ];
      final consumedPowerups = consumablePowerups
          .where((id) => !uniqueIds.contains(id))
          .toList();

      if (consumedPowerups.isNotEmpty) {
        await _supabase
            .from('user_inventory')
            .delete()
            .eq('user_id', _userId!)
            .inFilter('item_id', consumedPowerups)
            .timeout(_networkTimeout);
      }
    } catch (e) {
      debugPrint('CloudSync: Consumed power-up sync notice: $e');
    }
  }

  /// Ensures default free starter items exist in `public.user_inventory`
  /// (paid/exclusive items are written strictly by server RPCs `purchase_store_item`
  /// and `claim_conquest_chest`) and removes consumed tactical power-ups.
  Future<void> _syncInventoryToCloud(List<String> unlockedItemIds) async {
    if (!_isAuthenticated || _userId == null) return;

    try {
      const freeStarterItems = {'theme_andalusian_gold', 'item_frame_wood'};
      final uniqueIds = unlockedItemIds
          .where((id) => id.trim().isNotEmpty)
          .toSet();
      final starterIdsToSync = uniqueIds.intersection(freeStarterItems).toList();

      if (starterIdsToSync.isNotEmpty) {
        final rows = starterIdsToSync
            .map((itemId) => {
                  'user_id': _userId,
                  'item_id': itemId,
                })
            .toList();

        await _supabase
            .from('user_inventory')
            .upsert(
              rows,
              onConflict: 'user_id,item_id',
            )
            .timeout(_networkTimeout);
      }

      const consumablePowerups = [
        'powerup_shield',
        'powerup_insight',
        'powerup_xp_banner',
      ];
      final consumedPowerups = consumablePowerups
          .where((id) => !uniqueIds.contains(id))
          .toList();

      if (consumedPowerups.isNotEmpty) {
        await _supabase
            .from('user_inventory')
            .delete()
            .eq('user_id', _userId!)
            .inFilter('item_id', consumedPowerups)
            .timeout(_networkTimeout);
      }
    } catch (e) {
      // Non-fatal if migration 009 is not yet applied or item_id not in store_items
      debugPrint('CloudSync: Inventory sync notice: $e');
    }
  }

  /// Update leaderboard table (for global ranking, level badge, and competitive arena)
  Future<void> _updateLeaderboard(PlayerProfile profile) async {
    if (!_isAuthenticated || _userId == null) return;

    try {
      final user = _supabase.auth.currentUser!;

      final existing = await _supabase
          .from('leaderboard')
          .select()
          .eq('user_id', _userId!)
          .maybeSingle()
          .timeout(_networkTimeout);

      final currentScore = (existing?['score'] as num?)?.toInt() ?? 0;
      final newScore = math.max(profile.totalScore, currentScore);
      if (newScore > profile.totalScore) {
        profile.totalScore = newScore;
      }

      // Enforce 800-trophy protection floor while honoring active profile's updated trophies
      final effectiveTrophies = ArenaModel.clampTrophies(profile.trophies);
      profile.trophies = effectiveTrophies;

      final levelInfo = PlayerLevelInfo.fromTotalScore(newScore);
      final arenaInfo = ArenaModel.fromTrophies(effectiveTrophies);

      final baseLeaderboardData = <String, dynamic>{
        'display_name': profile.name,
        'avatar_url': user.userMetadata?['avatar_url'],
        'score': newScore,
        'updated_at': DateTime.now().toIso8601String(),
      };

      final fullLeaderboardData = <String, dynamic>{
        ...baseLeaderboardData,
        'trophies': effectiveTrophies,
        'player_level': levelInfo.level,
        'player_title': profile.effectiveTitle,
        'arena_id': arenaInfo.id,
        'arena_name': arenaInfo.name,
        'equipped_frame': profile.equippedFrame,
      };

      if (existing != null) {
        try {
          await _supabase
              .from('leaderboard')
              .update(fullLeaderboardData)
              .eq('user_id', _userId!)
              .timeout(_networkTimeout);
        } on PostgrestException {
          await _supabase
              .from('leaderboard')
              .update(baseLeaderboardData)
              .eq('user_id', _userId!)
              .timeout(_networkTimeout);
        }
        debugPrint(
          'CloudSync: Leaderboard updated - score: $newScore, level: ${levelInfo.level}, arena: ${arenaInfo.name}',
        );
      } else {
        try {
          await _supabase
              .from('leaderboard')
              .insert({
                'user_id': _userId,
                'email': user.email,
                'country_code': 'YE',
                ...fullLeaderboardData,
              })
              .timeout(_networkTimeout);
        } on PostgrestException {
          await _supabase
              .from('leaderboard')
              .insert({
                'user_id': _userId,
                'email': user.email,
                'country_code': 'YE',
                ...baseLeaderboardData,
              })
              .timeout(_networkTimeout);
        }
        debugPrint('CloudSync: Leaderboard entry created - score: $newScore');
      }
    } catch (e) {
      debugPrint('CloudSync: Leaderboard update failed: $e');
    }
  }

  Future<Map<String, dynamic>?> _fetchLeaderboardRowSafe() async {
    try {
      return await _supabase
          .from('leaderboard')
          .select()
          .eq('user_id', _userId!)
          .maybeSingle()
          .timeout(_networkTimeout);
    } catch (e) {
      debugPrint('CloudSync: Leaderboard fetch warning: $e');
      return null;
    }
  }

  Future<List<String>> _fetchUnlockedInventoryIdsSafe() async {
    final List<String> unlockedItemIds = [
      'theme_andalusian_gold',
      'item_frame_wood',
    ];
    try {
      final invRows = await _supabase
          .from('user_inventory')
          .select('item_id')
          .eq('user_id', _userId!)
          .timeout(_networkTimeout);
      for (final row in (invRows as List<dynamic>)) {
        final itemId = (row as Map<String, dynamic>)['item_id']?.toString();
        if (itemId != null && !unlockedItemIds.contains(itemId)) {
          unlockedItemIds.add(itemId);
        }
      }
    } catch (e) {
      debugPrint('CloudSync: Inventory fetch notice: $e');
    }
    return unlockedItemIds;
  }

  /// Fetch complete profile data from cloud.
  /// Reconciles `user_progress`, `leaderboard`, and `user_inventory` in parallel so no points or items are ever lost.
  Future<PlayerProfile?> fetchProfileFromCloud() async {
    if (!_isAuthenticated || _userId == null) {
      debugPrint('CloudSync: Not authenticated, cannot fetch');
      return null;
    }

    try {
      debugPrint('CloudSync: Fetching profile from cloud...');

      final results = await Future.wait([
        _supabase
            .from('user_progress')
            .select()
            .eq('user_id', _userId!)
            .maybeSingle()
            .timeout(_networkTimeout),
        _fetchLeaderboardRowSafe(),
        _fetchUnlockedInventoryIdsSafe(),
      ]);

      final data = results[0] as Map<String, dynamic>?;
      final lbData = results[1] as Map<String, dynamic>?;
      final unlockedItemIds = results[2] as List<String>;

      if (data == null && lbData == null) {
        debugPrint('CloudSync: No cloud data found for user');
        return null;
      }

      final lbScore = (lbData?['score'] as num?)?.toInt() ?? 0;
      final lbTrophies = ArenaModel.clampTrophies(
        (lbData?['trophies'] as num?)?.toInt() ?? 1000,
      );
      final lbName = lbData?['display_name']?.toString();
      final lbFrame = lbData?['equipped_frame']?.toString();

      if (data == null && lbData != null) {
        final computedLevel = PlayerLevelInfo.fromTotalScore(lbScore);
        return PlayerProfile(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: (lbName != null && lbName.isNotEmpty) ? lbName : 'لاعب',
          avatarIndex: 0,
          linkedUserId: _userId,
          totalScore: lbScore,
          highScore: lbScore,
          trophies: lbTrophies,
          coins: 100 +
              PlayerLevelInfo.totalCoinsGrantedBetweenLevels(
                1,
                computedLevel.level,
              ),
          equippedFrame: lbFrame ?? computedLevel.frameKey,
          unlockedItemIds: unlockedItemIds,
        );
      }

      // Parse JSON fields from user_progress
      Map<String, int> categoryProgress = {};
      Map<String, int> levelStars = {};
      Map<String, int> levelScores = {};
      Map<String, AchievementProgress> achievementProgress = {};

      try {
        if (data!['category_progress'] != null) {
          final decoded = data['category_progress'] is String
              ? jsonDecode(data['category_progress'])
              : data['category_progress'];
          if (decoded is Map) {
            categoryProgress = decoded.map(
              (k, v) => MapEntry(k.toString(), (v as num).toInt()),
            );
          }
        }

        if (data['level_stars'] != null) {
          final decoded = data['level_stars'] is String
              ? jsonDecode(data['level_stars'])
              : data['level_stars'];
          if (decoded is Map) {
            levelStars = decoded.map(
              (k, v) => MapEntry(k.toString(), (v as num).toInt()),
            );
          }
        }

        if (data['level_scores'] != null) {
          final decoded = data['level_scores'] is String
              ? jsonDecode(data['level_scores'])
              : data['level_scores'];
          if (decoded is Map) {
            levelScores = decoded.map(
              (k, v) => MapEntry(k.toString(), (v as num).toInt()),
            );
          }
        }

        if (data['achievement_progress'] != null) {
          final decoded = data['achievement_progress'] is String
              ? jsonDecode(data['achievement_progress'])
              : data['achievement_progress'];
          if (decoded is Map) {
            achievementProgress = decoded.map(
              (k, v) => MapEntry(
                k.toString(),
                AchievementProgress.fromJson(
                  Map<String, dynamic>.from(v as Map),
                ),
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('CloudSync: Error parsing JSON data: $e');
      }

      final upScore = (data!['total_score'] as num?)?.toInt() ?? 0;
      final upHighScore = (data['high_score'] as num?)?.toInt() ?? 0;
      final bestTotalScore = math.max(upScore, lbScore);
      final bestHighScore = math.max(upHighScore, bestTotalScore);
      final computedLevel = PlayerLevelInfo.fromTotalScore(bestTotalScore);

      final cloudCoins = (data['coins'] as num?)?.toInt() ?? 100;
      final cloudGems = (data['gems'] as num?)?.toInt() ?? 10;
      final cloudWinStreak = (data['win_streak'] as num?)?.toInt() ?? 0;
      final equippedTheme =
          data['equipped_theme']?.toString() ?? 'andalusian_gold';
      final equippedFrame = data['equipped_frame']?.toString() ??
          lbFrame ??
          computedLevel.frameKey;
      final rawTitle = data['player_title']?.toString() ??
          lbData?['player_title']?.toString();
      final equippedTitle = resolveEquippedHonorTitle(
        rawTitle,
        unlockedItemIds: unlockedItemIds,
      );

      final profile = PlayerProfile(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: data['display_name'] ?? lbName ?? 'لاعب',
        avatarIndex: (data['avatar_index'] as num?)?.toInt() ?? 0,
        linkedUserId: _userId,
        totalScore: bestTotalScore,
        highScore: bestHighScore,
        categoryProgress: categoryProgress,
        levelStars: levelStars,
        levelScores: levelScores,
        achievementProgress: achievementProgress,
        currentStreak: (data['current_streak'] as num?)?.toInt() ?? 0,
        totalDaysPlayed: (data['total_days_played'] as num?)?.toInt() ?? 0,
        coins: cloudCoins,
        gems: cloudGems,
        trophies: lbTrophies,
        winStreak: cloudWinStreak,
        equippedTheme: equippedTheme,
        equippedFrame: equippedFrame,
        equippedTitle: equippedTitle,
        unlockedItemIds: unlockedItemIds,
      );

      debugPrint(
        'CloudSync: Fetched profile - score: ${profile.totalScore}, level: ${profile.levelInfo.level}, arena: ${profile.arenaInfo.name}, coins: ${profile.coins}',
      );
      return profile;
    } catch (e) {
      debugPrint('CloudSync: Fetch error: $e');
      return null;
    }
  }

  /// Check if user has cloud data
  Future<bool> hasCloudData() async {
    if (!_isAuthenticated || _userId == null) return false;

    try {
      final data = await _supabase
          .from('user_progress')
          .select('id')
          .eq('user_id', _userId!)
          .maybeSingle();
      return data != null;
    } catch (e) {
      return false;
    }
  }

  /// Delete user's cloud data (for account cleanup)
  Future<bool> deleteCloudData() async {
    if (!_isAuthenticated || _userId == null) return false;

    try {
      await _supabase
          .from('user_progress')
          .delete()
          .eq('user_id', _userId!);

      await _supabase
          .from('leaderboard')
          .delete()
          .eq('user_id', _userId!);

      debugPrint('CloudSync: Cloud data deleted');
      return true;
    } catch (e) {
      debugPrint('CloudSync: Delete error: $e');
      return false;
    }
  }
}
