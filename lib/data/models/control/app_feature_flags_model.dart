/// Dynamic operational limits managed via `app_release_config.dynamic_settings`.
class AppDynamicSettings {
  final int dmTtlDays;
  final int dmReportFreezeDays;
  final int dmRateLimitSeconds;
  final int dmMaxChars;
  final int maxFriendsLimit;

  const AppDynamicSettings({
    this.dmTtlDays = 14,
    this.dmReportFreezeDays = 30,
    this.dmRateLimitSeconds = 2,
    this.dmMaxChars = 300,
    this.maxFriendsLimit = 50,
  });

  factory AppDynamicSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const AppDynamicSettings();
    return AppDynamicSettings(
      dmTtlDays: ((json['dm_ttl_days'] as num?)?.toInt() ?? 14).clamp(3, 90),
      dmReportFreezeDays:
          ((json['dm_report_freeze_days'] as num?)?.toInt() ?? 30).clamp(7, 180),
      dmRateLimitSeconds:
          ((json['dm_rate_limit_seconds'] as num?)?.toInt() ?? 2).clamp(1, 30),
      dmMaxChars: ((json['dm_max_chars'] as num?)?.toInt() ?? 300).clamp(50, 500),
      maxFriendsLimit:
          ((json['max_friends_limit'] as num?)?.toInt() ?? 50).clamp(5, 200),
    );
  }

  Map<String, dynamic> toJson() => {
        'dm_ttl_days': dmTtlDays,
        'dm_report_freeze_days': dmReportFreezeDays,
        'dm_rate_limit_seconds': dmRateLimitSeconds,
        'dm_max_chars': dmMaxChars,
        'max_friends_limit': maxFriendsLimit,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppDynamicSettings &&
          dmTtlDays == other.dmTtlDays &&
          dmReportFreezeDays == other.dmReportFreezeDays &&
          dmRateLimitSeconds == other.dmRateLimitSeconds &&
          dmMaxChars == other.dmMaxChars &&
          maxFriendsLimit == other.maxFriendsLimit;

  @override
  int get hashCode => Object.hash(
        dmTtlDays,
        dmReportFreezeDays,
        dmRateLimitSeconds,
        dmMaxChars,
        maxFriendsLimit,
      );
}

/// Feature toggles controlled remotely via `app_release_config.feature_flags`.
/// Supports all 24 sovereign global controls across gameplay, social, and UX.
class AppFeatureFlags {
  final bool onlineMultiplayer;
  final bool ghostMatches;
  final bool privateRooms;
  final bool knightsStore;
  final bool showEventBanner;
  final bool dailyChallenges;
  final bool royalInbox;
  final bool liveAnnouncementPing;
  final bool wiseTeacherMode;
  final bool diwanChat;
  final bool guildsArenas;
  final bool quickPhrases;
  final bool liveArenaHostRestricted;

  // 11 new sovereign v1.4.0 flags (existing + new features):
  final bool conquestMap;
  final bool islamicLibrary;
  final bool viralShareCards;
  final bool floatingZikrCapsule;
  final bool homeWidget;
  final bool localMultiplayer;
  final bool globalLeaderboard;
  final bool friendships;
  final bool guildChat;
  final bool privateChat;
  final bool privateChatFreeText;

  // 2 new Plan 22 flags (Multi-Mode Puzzle Engine & Islamic Word Oasis):
  final bool puzzleOasis;
  final bool multiModePuzzles;

  final Map<String, bool> rawFlags;

  const AppFeatureFlags({
    this.onlineMultiplayer = true,
    this.ghostMatches = true,
    this.privateRooms = true,
    this.knightsStore = true,
    this.showEventBanner = true,
    this.dailyChallenges = true,
    this.royalInbox = true,
    this.liveAnnouncementPing = true,
    this.wiseTeacherMode = true,
    this.diwanChat = true,
    this.guildsArenas = true,
    this.quickPhrases = true,
    this.liveArenaHostRestricted = true,
    this.conquestMap = true,
    this.islamicLibrary = true,
    this.viralShareCards = true,
    this.floatingZikrCapsule = true,
    this.homeWidget = true,
    this.localMultiplayer = true,
    this.globalLeaderboard = true,
    this.friendships = true,
    this.guildChat = true,
    this.privateChat = true,
    this.privateChatFreeText = true,
    this.puzzleOasis = true,
    this.multiModePuzzles = true,
    this.rawFlags = const {
      'online_multiplayer': true,
      'ghost_matches': true,
      'private_rooms': true,
      'knights_store': true,
      'show_event_banner': true,
      'daily_challenges': true,
      'royal_inbox': true,
      'live_announcement_ping': true,
      'wise_teacher_mode': true,
      'diwan_chat': true,
      'guilds_arenas': true,
      'quick_phrases': true,
      'live_arena_host_restricted': true,
      'conquest_map': true,
      'islamic_library': true,
      'viral_share_cards': true,
      'floating_zikr_capsule': true,
      'home_widget': true,
      'local_multiplayer': true,
      'global_leaderboard': true,
      'friendships': true,
      'guild_chat': true,
      'private_chat': true,
      'private_chat_free_text': true,
      'puzzle_oasis': true,
      'multi_mode_puzzles': true,
    },
  });

  factory AppFeatureFlags.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const AppFeatureFlags();
    final map = <String, bool>{};
    for (final entry in json.entries) {
      final v = entry.value;
      if (v is bool) {
        map[entry.key] = v;
      } else if (v is String) {
        map[entry.key] = v.toLowerCase() == 'true';
      }
    }
    final mergedRaw = <String, bool>{
      ...const AppFeatureFlags().rawFlags,
      ...map,
    };
    return AppFeatureFlags(
      onlineMultiplayer: mergedRaw['online_multiplayer'] ?? true,
      ghostMatches: mergedRaw['ghost_matches'] ?? true,
      privateRooms: mergedRaw['private_rooms'] ?? true,
      knightsStore: mergedRaw['knights_store'] ?? true,
      showEventBanner: mergedRaw['show_event_banner'] ?? true,
      dailyChallenges: mergedRaw['daily_challenges'] ?? true,
      royalInbox: mergedRaw['royal_inbox'] ?? true,
      liveAnnouncementPing: mergedRaw['live_announcement_ping'] ?? true,
      wiseTeacherMode: mergedRaw['wise_teacher_mode'] ?? true,
      diwanChat: mergedRaw['diwan_chat'] ?? true,
      guildsArenas: mergedRaw['guilds_arenas'] ?? true,
      quickPhrases: mergedRaw['quick_phrases'] ?? true,
      liveArenaHostRestricted: mergedRaw['live_arena_host_restricted'] ?? true,
      conquestMap: mergedRaw['conquest_map'] ?? true,
      islamicLibrary: mergedRaw['islamic_library'] ?? true,
      viralShareCards: mergedRaw['viral_share_cards'] ?? true,
      floatingZikrCapsule: mergedRaw['floating_zikr_capsule'] ?? true,
      homeWidget: mergedRaw['home_widget'] ?? true,
      localMultiplayer: mergedRaw['local_multiplayer'] ?? true,
      globalLeaderboard: mergedRaw['global_leaderboard'] ?? true,
      friendships: mergedRaw['friendships'] ?? true,
      guildChat: mergedRaw['guild_chat'] ?? true,
      privateChat: mergedRaw['private_chat'] ?? true,
      privateChatFreeText: mergedRaw['private_chat_free_text'] ?? true,
      puzzleOasis: mergedRaw['puzzle_oasis'] ?? true,
      multiModePuzzles: mergedRaw['multi_mode_puzzles'] ?? true,
      rawFlags: mergedRaw,
    );
  }

  bool isEnabled(String key, {bool defaultValue = true}) {
    switch (key) {
      case 'online_multiplayer':
        return onlineMultiplayer;
      case 'ghost_matches':
        return ghostMatches;
      case 'private_rooms':
        return privateRooms;
      case 'knights_store':
        return knightsStore;
      case 'show_event_banner':
        return showEventBanner;
      case 'daily_challenges':
        return dailyChallenges;
      case 'royal_inbox':
        return royalInbox;
      case 'live_announcement_ping':
        return liveAnnouncementPing;
      case 'wise_teacher_mode':
        return wiseTeacherMode;
      case 'diwan_chat':
        return diwanChat;
      case 'guilds_arenas':
        return guildsArenas;
      case 'quick_phrases':
        return quickPhrases;
      case 'live_arena_host_restricted':
        return liveArenaHostRestricted;
      case 'conquest_map':
        return conquestMap;
      case 'islamic_library':
        return islamicLibrary;
      case 'viral_share_cards':
        return viralShareCards;
      case 'floating_zikr_capsule':
        return floatingZikrCapsule;
      case 'home_widget':
        return homeWidget;
      case 'local_multiplayer':
        return localMultiplayer;
      case 'global_leaderboard':
        return globalLeaderboard;
      case 'friendships':
        return friendships;
      case 'guild_chat':
        return guildChat;
      case 'private_chat':
        return privateChat;
      case 'private_chat_free_text':
        return privateChatFreeText;
      case 'puzzle_oasis':
        return puzzleOasis;
      case 'multi_mode_puzzles':
        return multiModePuzzles;
      default:
        return rawFlags[key] ?? defaultValue;
    }
  }

  Map<String, dynamic> toJson() => {
        ...rawFlags,
        'online_multiplayer': onlineMultiplayer,
        'ghost_matches': ghostMatches,
        'private_rooms': privateRooms,
        'knights_store': knightsStore,
        'show_event_banner': showEventBanner,
        'daily_challenges': dailyChallenges,
        'royal_inbox': royalInbox,
        'live_announcement_ping': liveAnnouncementPing,
        'wise_teacher_mode': wiseTeacherMode,
        'diwan_chat': diwanChat,
        'guilds_arenas': guildsArenas,
        'quick_phrases': quickPhrases,
        'live_arena_host_restricted': liveArenaHostRestricted,
        'conquest_map': conquestMap,
        'islamic_library': islamicLibrary,
        'viral_share_cards': viralShareCards,
        'floating_zikr_capsule': floatingZikrCapsule,
        'home_widget': homeWidget,
        'local_multiplayer': localMultiplayer,
        'global_leaderboard': globalLeaderboard,
        'friendships': friendships,
        'guild_chat': guildChat,
        'private_chat': privateChat,
        'private_chat_free_text': privateChatFreeText,
        'puzzle_oasis': puzzleOasis,
        'multi_mode_puzzles': multiModePuzzles,
      };
}
