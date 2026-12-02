/// Per-player dynamic moderation, ban, mute & tri-state feature overrides.
class PlayerPermissions {
  final bool isBanned;
  final DateTime? bannedUntil;
  final String banReason;
  final bool isDiwanMuted;
  final DateTime? diwanMutedUntil;
  final String diwanMuteReason;
  final bool canUseOnline;
  final bool canUseDiwan;
  final bool canUseGuilds;

  /// Tri-state override:
  /// - `null`: inherit global `live_arena_host_restricted` policy
  /// - `true`: authorized Teacher/Host override
  /// - `false`: explicitly denied individually
  final bool? canHostLiveArenas;
  final bool effectiveCanHostLiveArenas;

  /// Tri-state per-player feature override map:
  /// - key absent: inherit global `app_release_config.feature_flags[key]`
  /// - `true`: force-allow (even if globally OFF)
  /// - `false`: force-deny (even if globally ON)
  final Map<String, bool> featureOverrides;
  final bool allowPrivateMessagesFromFriends;
  final bool isOwner;
  final String notes;

  const PlayerPermissions({
    this.isBanned = false,
    this.bannedUntil,
    this.banReason = '',
    this.isDiwanMuted = false,
    this.diwanMutedUntil,
    this.diwanMuteReason = '',
    this.canUseOnline = true,
    this.canUseDiwan = true,
    this.canUseGuilds = true,
    this.canHostLiveArenas,
    this.effectiveCanHostLiveArenas = false,
    this.featureOverrides = const {},
    this.allowPrivateMessagesFromFriends = true,
    this.isOwner = false,
    this.notes = '',
  });

  bool get bypassMaintenance => featureOverrides['bypass_maintenance'] == true;

  bool? overrideFor(String featureKey) => featureOverrides[featureKey];

  bool isEffectivelyBannedAt(DateTime nowUtc) {
    if (!isBanned) return false;
    if (bannedUntil == null) return true;
    return bannedUntil!.toUtc().isAfter(nowUtc.toUtc());
  }

  bool get isEffectivelyBannedNow => isEffectivelyBannedAt(DateTime.now().toUtc());

  bool isEffectivelyDiwanMutedAt(DateTime nowUtc) {
    if (!isDiwanMuted) return false;
    if (diwanMutedUntil == null) return true;
    return diwanMutedUntil!.toUtc().isAfter(nowUtc.toUtc());
  }

  bool get isEffectivelyDiwanMutedNow =>
      isEffectivelyDiwanMutedAt(DateTime.now().toUtc());

  factory PlayerPermissions.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const PlayerPermissions();
    final rawHost = json['can_host_live_arenas'];
    bool? parsedHost;
    if (rawHost is bool) {
      parsedHost = rawHost;
    } else if (rawHost is String) {
      final norm = rawHost.trim().toLowerCase();
      if (norm == 'true') parsedHost = true;
      if (norm == 'false') parsedHost = false;
    }

    final overridesMap = <String, bool>{};
    final rawOverrides = json['feature_overrides'];
    if (rawOverrides is Map) {
      for (final entry in rawOverrides.entries) {
        final v = entry.value;
        if (v is bool) {
          overridesMap[entry.key.toString()] = v;
        } else if (v is String) {
          final norm = v.trim().toLowerCase();
          if (norm == 'true') overridesMap[entry.key.toString()] = true;
          if (norm == 'false') overridesMap[entry.key.toString()] = false;
        }
      }
    }

    return PlayerPermissions(
      isBanned: json['is_banned'] as bool? ?? false,
      bannedUntil: json['banned_until'] != null
          ? DateTime.tryParse(json['banned_until'].toString())
          : null,
      banReason: (json['ban_reason'] as String?) ?? '',
      isDiwanMuted: json['is_diwan_muted'] as bool? ?? false,
      diwanMutedUntil: json['diwan_muted_until'] != null
          ? DateTime.tryParse(json['diwan_muted_until'].toString())
          : null,
      diwanMuteReason: (json['diwan_mute_reason'] as String?) ?? '',
      canUseOnline: json['can_use_online'] as bool? ?? true,
      canUseDiwan: json['can_use_diwan'] as bool? ?? true,
      canUseGuilds: json['can_use_guilds'] as bool? ?? true,
      canHostLiveArenas: parsedHost,
      effectiveCanHostLiveArenas:
          json['effective_can_host_live_arenas'] as bool? ??
              (parsedHost ?? false),
      featureOverrides: Map<String, bool>.unmodifiable(overridesMap),
      allowPrivateMessagesFromFriends:
          json['allow_private_messages_from_friends'] as bool? ?? true,
      isOwner: json['is_owner'] as bool? ?? false,
      notes: (json['notes'] as String?) ?? '',
    );
  }

  PlayerPermissions copyWith({
    bool? allowPrivateMessagesFromFriends,
    Map<String, bool>? featureOverrides,
  }) {
    return PlayerPermissions(
      isBanned: isBanned,
      bannedUntil: bannedUntil,
      banReason: banReason,
      isDiwanMuted: isDiwanMuted,
      diwanMutedUntil: diwanMutedUntil,
      diwanMuteReason: diwanMuteReason,
      canUseOnline: canUseOnline,
      canUseDiwan: canUseDiwan,
      canUseGuilds: canUseGuilds,
      canHostLiveArenas: canHostLiveArenas,
      effectiveCanHostLiveArenas: effectiveCanHostLiveArenas,
      featureOverrides: featureOverrides ?? this.featureOverrides,
      allowPrivateMessagesFromFriends: allowPrivateMessagesFromFriends ??
          this.allowPrivateMessagesFromFriends,
      isOwner: isOwner,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'is_banned': isBanned,
        'banned_until': bannedUntil?.toUtc().toIso8601String(),
        'ban_reason': banReason,
        'is_diwan_muted': isDiwanMuted,
        'diwan_muted_until': diwanMutedUntil?.toUtc().toIso8601String(),
        'diwan_mute_reason': diwanMuteReason,
        'can_use_online': canUseOnline,
        'can_use_diwan': canUseDiwan,
        'can_use_guilds': canUseGuilds,
        'can_host_live_arenas': canHostLiveArenas,
        'effective_can_host_live_arenas': effectiveCanHostLiveArenas,
        'feature_overrides': featureOverrides,
        'allow_private_messages_from_friends': allowPrivateMessagesFromFriends,
        'is_owner': isOwner,
        'notes': notes,
      };
}
