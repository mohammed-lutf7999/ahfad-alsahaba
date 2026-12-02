import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ahfad_alsahaba/core/app_theme.dart';
import 'package:ahfad_alsahaba/core/profanity_filter.dart';
import 'package:ahfad_alsahaba/data/local/shared_prefs_service.dart';
import 'package:ahfad_alsahaba/data/models/app_control_models.dart';
import 'package:ahfad_alsahaba/data/models/chat_message_model.dart';
import 'package:ahfad_alsahaba/data/services/admin_service.dart';
import 'package:ahfad_alsahaba/data/services/app_control_service.dart';
import 'package:ahfad_alsahaba/data/services/chat_service.dart';
import 'package:ahfad_alsahaba/data/services/friends_and_dm_service.dart';
import 'package:ahfad_alsahaba/ui/screens/admin/moderation/owner_private_chats_tab.dart';
import 'package:ahfad_alsahaba/ui/screens/admin/players/player_feature_overrides_section.dart';
import 'package:ahfad_alsahaba/ui/screens/chat/guild_chat_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/social/friends_hub_screen.dart';
import 'package:ahfad_alsahaba/ui/screens/social/private_chat_screen.dart';

Widget _rtlPhone(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(360, 800)),
        child: child,
      ),
    ),
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefsService.init();
    AppControlService.instance.resetForTesting();
    ProfanityFilter.resetToDefaultsForTesting();
    ChatService.instance.resetForTesting();
    FriendsAndDmService.instance.resetForTesting();
    AdminService().resetForTesting();
  });

  group('M34 — Sovereign 24-Flag Control Matrix & Tri-State Precedence', () {
    test('parses all 24 global flags, dynamic settings clamping & owner role', () {
      final snap = AppControlSnapshot.fromJson({
        'config_version': 9,
        'cms_version': 4,
        'ethics_version': 3,
        'is_admin': true,
        'is_owner': true,
        'player_permissions': {
          'is_banned': false,
          'is_owner': true,
          'allow_private_messages_from_friends': false,
          'feature_overrides': {
            'private_chat': true,
            'bypass_maintenance': true,
          },
        },
        'release_config': {
          'pinned_diwan_notice': 'مرحباً بالفرسان في الديوان',
          'ethics_version': 3,
          'dynamic_settings': {
            'dm_ttl_days': 999,
            'dm_report_freeze_days': 2,
            'dm_rate_limit_seconds': 5,
            'dm_max_chars': 250,
            'max_friends_limit': 100,
          },
          'feature_flags': {
            'conquest_map': false,
            'private_chat': false,
            'guild_chat': true,
            'floating_zikr_capsule': false,
          },
        },
      });

      expect(snap.isOwner, isTrue);
      expect(snap.ethicsVersion, 3);
      expect(snap.releaseConfig.pinnedDiwanNotice, 'مرحباً بالفرسان في الديوان');
      expect(snap.releaseConfig.dynamicSettings.dmTtlDays, 90);
      expect(snap.releaseConfig.dynamicSettings.dmReportFreezeDays, 7);
      expect(snap.releaseConfig.dynamicSettings.dmRateLimitSeconds, 5);
      expect(snap.releaseConfig.dynamicSettings.dmMaxChars, 250);
      expect(snap.releaseConfig.dynamicSettings.maxFriendsLimit, 100);
      expect(snap.releaseConfig.featureFlags.conquestMap, isFalse);
      expect(snap.releaseConfig.featureFlags.privateChat, isFalse);
      expect(snap.releaseConfig.featureFlags.guildChat, isTrue);
      expect(snap.releaseConfig.featureFlags.toJson().length, greaterThanOrEqualTo(24));
      expect(snap.playerPermissions.bypassMaintenance, isTrue);
      expect(snap.playerPermissions.allowPrivateMessagesFromFriends, isFalse);
    });

    test('tri-state precedence: force-allow > global OFF, force-deny > global ON, ban > all', () async {
      final ctrl = AppControlService.instance;
      ctrl.rpcStateFetcherOverride = ({
        required platform,
        required versionCode,
        required clientConfigVersion,
        playerCode,
      }) async => {
        'changed': true,
        'config_version': 2,
        'is_admin': false,
        'is_owner': false,
        'player_permissions': {
          'is_banned': false,
          'feature_overrides': {
            'private_chat': true,
            'conquest_map': false,
            'bypass_maintenance': true,
          },
        },
        'release_config': {
          'maintenance_mode': true,
          'feature_flags': {
            'private_chat': false,
            'conquest_map': true,
            'daily_challenges': false,
            'islamic_library': true,
          },
        },
      };

      await ctrl.syncControlState(force: true);

      // Force-allow overrides global OFF
      expect(ctrl.isFeatureEnabled('private_chat'), isTrue);
      // Force-deny overrides global ON
      expect(ctrl.isFeatureEnabled('conquest_map'), isFalse);
      // Inherit follows global OFF / ON
      expect(ctrl.isFeatureEnabled('daily_challenges'), isFalse);
      expect(ctrl.isFeatureEnabled('islamic_library'), isTrue);
      // Beta tester maintenance bypass
      expect(ctrl.canBypassMaintenance, isTrue);
      // Admin override always passes
      expect(ctrl.isFeatureEnabled('conquest_map', isAdminOverride: true), isTrue);

      // Now verify effective ban blocks even force-allow overrides
      ctrl.rpcStateFetcherOverride = ({
        required platform,
        required versionCode,
        required clientConfigVersion,
        playerCode,
      }) async => {
        'changed': true,
        'config_version': 3,
        'is_admin': false,
        'player_permissions': {
          'is_banned': true,
          'feature_overrides': {'private_chat': true},
        },
        'release_config': {
          'feature_flags': {'private_chat': true, 'islamic_library': true},
        },
      };
      await ctrl.syncControlState(force: true);
      expect(ctrl.isFeatureEnabled('private_chat'), isFalse);
      expect(ctrl.isFeatureEnabled('islamic_library'), isFalse);
    });
  });

  group('M34 — Dynamic Ethics Engine (0 False Positives + Dynamic Rules)', () {
    test('allows clean Arabic vocabulary and blocks insults, stretched words, URLs & phones', () {
      expect(ProfanityFilter.containsInappropriateContent('اكسب معنا نقاط كثيرة'), isFalse);
      expect(ProfanityFilter.containsInappropriateContent('مكسرات لذيذة في رمضان'), isFalse);
      expect(ProfanityFilter.containsInappropriateContent('مكتبة أحفاد الصحابة'), isFalse);
      expect(ProfanityFilter.containsInappropriateContent('تكسير الرقم القياسي'), isFalse);

      expect(ProfanityFilter.containsInappropriateContent('أنت حـمـاااار'), isTrue);
      expect(ProfanityFilter.containsInappropriateContent('زوروا https://t.me/spam'), isTrue);
      expect(ProfanityFilter.containsInappropriateContent('تواصل معي 00967771234567'), isTrue);
    });

    test('applies dynamic dictionary payload with custom banned & whitelisted words', () {
      expect(ProfanityFilter.containsInappropriateContent('كلمةممنوعةجديدة'), isFalse);
      ProfanityFilter.applyDictionaryPayload({
        'banned_words': [
          {'word': 'كلمةممنوعةجديدة', 'match_mode': 'exact_word', 'dialect_tag': 'general'},
        ],
        'whitelist_words': ['كلمةسليمة'],
      }, version: 5);

      expect(ProfanityFilter.loadedVersion, 5);
      expect(ProfanityFilter.containsInappropriateContent('هذه كلمةممنوعةجديدة هنا'), isTrue);
      expect(ProfanityFilter.containsInappropriateContent('هذه كلمةسليمة جدا'), isFalse);
    });
  });

  group('M34 — Social & Chat v2 Services (Zero Idle Realtime + Clear Local State)', () {
    test('FriendsHub loads via RPC with ZERO Realtime channels and clears cleanly', () async {
      final dm = FriendsAndDmService.instance;
      dm.isAuthenticatedOverride = true;
      dm.currentUserIdOverride = 'u-me';
      dm.hubFetcherOverride = () async => {
        'friends': [
          {
            'friendship_id': 'f1',
            'friend_user_id': 'u-friend',
            'display_name': 'طارق بن زياد',
            'player_code': 'SAH-9999',
            'trophies': 1500,
            'player_level': 6,
          },
        ],
        'incoming_requests': [],
        'outgoing_requests': [],
        'blocked_users': [],
        'allow_private_messages_from_friends': true,
      };
      dm.conversationsFetcherOverride = () async => [
        {
          'conversation_key': 'u-friend_u-me',
          'other_user_id': 'u-friend',
          'other_display_name': 'طارق بن زياد',
          'other_player_code': 'SAH-9999',
          'last_message_preview': 'السلام عليكم يا أخي',
          'message_count': 2,
          'unread_count': 1,
          'is_frozen': false,
          'is_friend': true,
        },
      ];

      await dm.loadFriendsAndConversations();
      expect(dm.hub.friends.length, 1);
      expect(dm.conversations.length, 1);
      expect(dm.totalUnreadCount, 1);
      // Zero idle WebSockets on Hub!
      expect(dm.hasActiveRealtimeChannel, isFalse);

      await dm.clearLocalState();
      expect(dm.hub.friends, isEmpty);
      expect(dm.conversations, isEmpty);
    });

    test('ChatMessageModel parses v2 reply & reactions fields cleanly', () {
      final m = ChatMessageModel.fromJson({
        'id': 'm1',
        'user_id': 'u1',
        'display_name': 'خالد',
        'content': 'بارك الله فيك',
        'reply_to_id': 'm0',
        'reply_preview': 'أحمد: السلام عليكم',
        'reactions_summary': {
          '👍': ['u1', 'u2'],
          '⚔️': ['u3'],
        },
        'created_at': '2026-12-01T10:00:00Z',
      });
      expect(m.hasReply, isTrue);
      expect(m.replyPreview, 'أحمد: السلام عليكم');
      expect(m.reactionsSummary['👍']?.length, 2);
      expect(m.reactionsSummary['⚔️']?.length, 1);
    });
  });

  group('M34 — 360x800dp RTL Widget Render & Zero-Overflow Verification', () {
    testWidgets('FriendsHubScreen renders cleanly with tabs and zero overflow', (tester) async {
      final dm = FriendsAndDmService.instance;
      dm.isAuthenticatedOverride = true;
      dm.currentUserIdOverride = 'u-me';
      dm.hubFetcherOverride = () async => {
        'friends': [
          {
            'friendship_id': 'f1',
            'friend_user_id': 'u-f1',
            'display_name': 'فارس الأندلس',
            'player_code': 'SAH-4444',
            'trophies': 1250,
            'player_level': 4,
          },
        ],
        'incoming_requests': [],
        'outgoing_requests': [],
        'blocked_users': [],
      };
      dm.conversationsFetcherOverride = () async => [
        {
          'conversation_key': 'u-f1_u-me',
          'other_user_id': 'u-f1',
          'other_display_name': 'فارس الأندلس',
          'last_message_preview': 'أدعوك لنزال خاص!',
          'unread_count': 2,
          'message_count': 4,
        },
      ];

      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pumpWidget(_rtlPhone(const FriendsHubScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('الأصدقاء والمحادثات الخاصة'), findsOneWidget);
      expect(find.text('فارس الأندلس'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PrivateChatScreen renders bubbles, invites, quick phrases & cleans up on dispose', (tester) async {
      final dm = FriendsAndDmService.instance;
      dm.isAuthenticatedOverride = true;
      dm.currentUserIdOverride = 'u-me';
      dm.threadFetcherOverride = (_) async => {
        'conversation_key': 'u-f1_u-me',
        'is_friend': true,
        'is_blocked': false,
        'is_frozen': false,
        'can_send_free_text': true,
        'messages': [
          {
            'id': 'pm1',
            'conversation_key': 'u-f1_u-me',
            'sender_id': 'u-f1',
            'receiver_id': 'u-me',
            'message_kind': 'challenge_invite',
            'content': '⚔️ أدعوك لنزال معرفي خاص! رمز الغرفة #123456',
            'metadata': {'room_code': '123456'},
            'created_at': '2026-12-01T12:00:00Z',
          },
        ],
      };

      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pumpWidget(
        _rtlPhone(
          const PrivateChatScreen(
            otherUserId: 'u-f1',
            otherDisplayName: 'سعد بن معاذ',
            otherPlayerCode: 'SAH-7777',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('سعد بن معاذ'), findsOneWidget);
      expect(find.textContaining('123456'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GuildChatScreen renders cleanly on 360x800dp RTL', (tester) async {
      final chat = ChatService.instance;
      chat.isAuthenticatedOverride = true;
      chat.messagesFetcherOverride = ({required channel, int limit = 40}) async => [
        {
          'id': 'gm1',
          'user_id': 'u-leader',
          'display_name': 'قائد الكتيبة',
          'content': 'استعدوا لمعركة الجمعة يا فرسان!',
          'channel': channel,
          'created_at': '2026-12-01T12:00:00Z',
        },
      ];

      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pumpWidget(
        _rtlPhone(
          const GuildChatScreen(guildId: 'g-1', guildName: 'أسود القادسية'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('أسود القادسية'), findsOneWidget);
      expect(find.textContaining('معركة الجمعة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OwnerPrivateChatsTab & PlayerFeatureOverridesSection render cleanly', (tester) async {
      AdminService().ownerPrivateThreadsOverride = ({
        required query,
        required filter,
        userId,
      }) async => [
        {
          'conversation_key': 'a_b',
          'user_a_name': 'أحمد',
          'user_b_name': 'يوسف',
          'last_message_preview': 'السلام عليكم',
          'has_active_reports': false,
        },
      ];

      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pumpWidget(
        _rtlPhone(const Scaffold(body: OwnerPrivateChatsTab())),
      );
      await tester.pumpAndSettle();
      expect(find.text('أحمد ↔ يوسف'), findsOneWidget);
      expect(tester.takeException(), isNull);

      Map<String, bool> overrides = {};
      await tester.pumpWidget(
        _rtlPhone(
          Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (ctx, setS) => PlayerFeatureOverridesSection(
                  overrides: overrides,
                  onOverrideChanged: (k, v) => setS(() {
                    if (v == null) {
                      overrides.remove(k);
                    } else {
                      overrides[k] = v;
                    }
                  }),
                  onApplyPreset: (next) => setS(() => overrides = Map.of(next)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tri_state_private_chat')));
      await tester.pump();
      expect(overrides['private_chat'], isTrue);
      await tester.tap(find.byKey(const Key('tri_state_private_chat')));
      await tester.pump();
      expect(overrides['private_chat'], isFalse);
      await tester.tap(find.byKey(const Key('tri_state_private_chat')));
      await tester.pump();
      expect(overrides.containsKey('private_chat'), isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
