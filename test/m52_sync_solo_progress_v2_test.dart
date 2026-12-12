import 'package:flutter_test/flutter_test.dart';
import 'package:ahfad_alsahaba/data/models/achievement_model.dart';
import 'package:ahfad_alsahaba/data/models/player_profile_model.dart';
import 'package:ahfad_alsahaba/data/services/cloud_sync_service.dart';

void main() {
  group('M52 Stage-2: sync_solo_progress_v2 payload & reconciliation', () {
    test('buildSoloSyncRpcParams encodes maps cleanly and respects syncStarters', () {
      final profile = PlayerProfile(
        id: 'p1',
        name: 'عمر بن الخطاب',
        avatarIndex: 3,
        totalScore: 1450,
        highScore: 1450,
        categoryProgress: {'quran': 4, 'seerah': 2},
        levelStars: {'quran_1': 3, 'quran_2': 2},
        levelScores: {'quran_1': 120},
        achievementProgress: {
          'first_win': AchievementProgress(
            achievementId: 'first_win',
            currentValue: 1,
            isUnlocked: true,
          ),
        },
        currentStreak: 6,
        totalDaysPlayed: 14,
        coins: 820,
        gems: 25,
        winStreak: 4,
        equippedTheme: 'andalusian_gold',
        equippedFrame: 'frame_wood',
      );

      final params = CloudSyncService.buildSoloSyncRpcParams(
        profile,
        syncSafeCoins: 720,
        syncStarters: true,
      );

      expect(params['p_display_name'], 'عمر بن الخطاب');
      expect(params['p_avatar_index'], 3);
      expect(params['p_total_score'], 1450);
      expect(params['p_high_score'], 1450);
      expect(params['p_category_progress'], isA<Map<String, int>>());
      expect(params['p_level_stars'], {'quran_1': 3, 'quran_2': 2});
      expect(params['p_level_scores'], {'quran_1': 120});
      expect(params['p_achievement_progress'], isA<Map<String, dynamic>>());
      expect(params['p_coins'], 720);
      expect(params['p_win_streak'], 4);
      expect(params['p_sync_starters'], isTrue);
      // Gems and trophies are never sent for client override
      expect(params.containsKey('p_gems'), isFalse);
      expect(params.containsKey('p_trophies'), isFalse);
    });

    test('applySoloSyncResponse reconciles authoritative server state without losing monotonic scores', () {
      final profile = PlayerProfile(
        id: 'p2',
        name: 'خالد',
        avatarIndex: 1,
        totalScore: 1200,
        highScore: 1200,
        coins: 400,
        gems: 9999, // spoofed local value
        trophies: 5000, // spoofed local value
        winStreak: 50, // spoofed local value
        equippedTheme: 'badr_meteors', // unowned
        equippedFrame: 'frame_conquest_ch10', // unowned
      );

      CloudSyncService.applySoloSyncResponse(
        profile,
        {
          'ok': true,
          'total_score': 1500,
          'high_score': 1500,
          'coins': 550,
          'gems': 15,
          'trophies': 1040,
          'win_streak': 2,
          'equipped_theme': 'andalusian_gold',
          'equipped_frame': 'frame_wood',
        },
        pendingUnreconciledConquestCoins: 0,
      );

      expect(profile.totalScore, 1500);
      expect(profile.highScore, 1500);
      expect(profile.coins, 550);
      expect(profile.gems, 15);
      expect(profile.trophies, 1040);
      expect(profile.winStreak, 2);
      expect(profile.equippedTheme, 'andalusian_gold');
      expect(profile.equippedFrame, 'frame_wood');
    });

    test('applySoloSyncResponse preserves provisional Conquest coins when pendingUnreconciledConquestCoins > 0', () {
      final profile = PlayerProfile(
        id: 'p3',
        name: 'سعد',
        avatarIndex: 2,
        totalScore: 2000,
        highScore: 2000,
        coins: 750, // includes 150 provisional offline Conquest coins
        gems: 10,
        trophies: 1000,
      );

      CloudSyncService.applySoloSyncResponse(
        profile,
        {
          'ok': true,
          'total_score': 1800, // lower than local -> keep local monotonic 2000
          'high_score': 1800,
          'coins': 600,
          'gems': 10,
          'trophies': 700, // clamped to 800 floor
          'win_streak': 0,
        },
        pendingUnreconciledConquestCoins: 150,
      );

      expect(profile.totalScore, 2000);
      expect(profile.highScore, 2000);
      expect(profile.coins, 750);
      expect(profile.trophies, 800);
    });
  });
}
