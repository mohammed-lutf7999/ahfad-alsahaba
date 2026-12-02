// Models for Friendships, User Blocks, and Mutual 1-to-1 Private Chats (v1.4.0).

class FriendProfileItem {
  final String friendshipId;
  final String userId;
  final String displayName;
  final String? playerCode;
  final int trophies;
  final int playerLevel;
  final DateTime? lastSeenAt;
  final DateTime? createdAt;

  const FriendProfileItem({
    required this.friendshipId,
    required this.userId,
    required this.displayName,
    this.playerCode,
    this.trophies = 1000,
    this.playerLevel = 1,
    this.lastSeenAt,
    this.createdAt,
  });

  factory FriendProfileItem.fromJson(Map<String, dynamic> json) {
    return FriendProfileItem(
      friendshipId: (json['friendship_id'] ?? json['id'] ?? '').toString(),
      userId: (json['friend_user_id'] ?? json['user_id'] ?? '').toString(),
      displayName: (json['display_name'] ?? 'فارس').toString(),
      playerCode: json['player_code']?.toString(),
      trophies: (json['trophies'] as num?)?.toInt() ?? 1000,
      playerLevel: (json['player_level'] as num?)?.toInt() ?? 1,
      lastSeenAt: json['last_seen_at'] != null
          ? DateTime.tryParse(json['last_seen_at'].toString())
          : null,
      createdAt: (json['created_at'] ?? json['friends_since']) != null
          ? DateTime.tryParse((json['created_at'] ?? json['friends_since']).toString())
          : null,
    );
  }
}

class BlockedUserItem {
  final String userId;
  final String displayName;
  final String? playerCode;
  final DateTime? createdAt;

  const BlockedUserItem({
    required this.userId,
    required this.displayName,
    this.playerCode,
    this.createdAt,
  });

  factory BlockedUserItem.fromJson(Map<String, dynamic> json) {
    return BlockedUserItem(
      userId: (json['user_id'] ?? '').toString(),
      displayName: (json['display_name'] ?? 'لاعب').toString(),
      playerCode: json['player_code']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class FriendsHubSnapshot {
  final List<FriendProfileItem> friends;
  final List<FriendProfileItem> incomingRequests;
  final List<FriendProfileItem> outgoingRequests;
  final List<BlockedUserItem> blockedUsers;
  final bool allowPrivateMessagesFromFriends;

  const FriendsHubSnapshot({
    this.friends = const [],
    this.incomingRequests = const [],
    this.outgoingRequests = const [],
    this.blockedUsers = const [],
    this.allowPrivateMessagesFromFriends = true,
  });

  factory FriendsHubSnapshot.fromJson(Map<String, dynamic> json) {
    List<FriendProfileItem> parseFriends(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((m) => FriendProfileItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }

    final blockedRaw = json['blocked_users'];
    final blocked = blockedRaw is List
        ? blockedRaw
            .whereType<Map>()
            .map((m) => BlockedUserItem.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : const <BlockedUserItem>[];

    return FriendsHubSnapshot(
      friends: parseFriends(json['friends']),
      incomingRequests: parseFriends(json['incoming_requests']),
      outgoingRequests: parseFriends(json['outgoing_requests']),
      blockedUsers: blocked,
      allowPrivateMessagesFromFriends:
          json['allow_private_messages_from_friends'] as bool? ?? true,
    );
  }
}

class PrivateConversationSummary {
  final String conversationKey;
  final String otherUserId;
  final String otherDisplayName;
  final String? otherPlayerCode;
  final String lastMessagePreview;
  final String? lastMessageSenderId;
  final DateTime? lastMessageAt;
  final int messageCount;
  final int unreadCount;
  final bool isFrozen;
  final String frozenReason;
  final bool isFriend;

  const PrivateConversationSummary({
    required this.conversationKey,
    required this.otherUserId,
    required this.otherDisplayName,
    this.otherPlayerCode,
    this.lastMessagePreview = '',
    this.lastMessageSenderId,
    this.lastMessageAt,
    this.messageCount = 0,
    this.unreadCount = 0,
    this.isFrozen = false,
    this.frozenReason = '',
    this.isFriend = true,
  });

  factory PrivateConversationSummary.fromJson(Map<String, dynamic> json) {
    return PrivateConversationSummary(
      conversationKey: (json['conversation_key'] ?? '').toString(),
      otherUserId: (json['other_user_id'] ?? '').toString(),
      otherDisplayName: (json['other_display_name'] ?? 'فارس').toString(),
      otherPlayerCode: json['other_player_code']?.toString(),
      lastMessagePreview: (json['last_message_preview'] ?? '').toString(),
      lastMessageSenderId: json['last_message_sender_id']?.toString(),
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.tryParse(json['last_message_at'].toString())
          : null,
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      isFrozen: json['is_frozen'] as bool? ?? false,
      frozenReason: (json['frozen_reason'] ?? '').toString(),
      isFriend: json['is_friend'] as bool? ?? true,
    );
  }
}

class PrivateMessageItem {
  final String id;
  final String conversationKey;
  final String senderId;
  final String receiverId;
  final String messageKind; // text | quick_phrase | challenge_invite | guild_invite
  final String content;
  final Map<String, dynamic> metadata;
  final bool isRead;
  final bool isReported;
  final bool isDeletedByAdmin;
  final DateTime? expiresAt;
  final DateTime createdAt;

  const PrivateMessageItem({
    required this.id,
    required this.conversationKey,
    required this.senderId,
    required this.receiverId,
    this.messageKind = 'text',
    required this.content,
    this.metadata = const {},
    this.isRead = false,
    this.isReported = false,
    this.isDeletedByAdmin = false,
    this.expiresAt,
    required this.createdAt,
  });

  bool get isChallengeInvite =>
      messageKind == 'challenge_invite' &&
      (inviteRoomCode?.trim().length == 6);

  bool get isGuildInvite =>
      messageKind == 'guild_invite' &&
      (inviteGuildId?.trim().isNotEmpty ?? false);

  String? get inviteRoomCode => metadata['room_code']?.toString();
  String? get inviteGuildId => metadata['guild_id']?.toString();
  String? get inviteGuildName => metadata['guild_name']?.toString();

  factory PrivateMessageItem.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    return PrivateMessageItem(
      id: (json['id'] ?? '').toString(),
      conversationKey: (json['conversation_key'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      receiverId: (json['receiver_id'] ?? '').toString(),
      messageKind: (json['message_kind'] ?? 'text').toString(),
      content: (json['content'] ?? '').toString(),
      metadata: rawMeta is Map
          ? Map<String, dynamic>.from(rawMeta)
          : const <String, dynamic>{},
      isRead: json['is_read'] as bool? ?? false,
      isReported: json['is_reported'] as bool? ?? false,
      isDeletedByAdmin: json['is_deleted_by_admin'] as bool? ?? false,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

class PrivateThreadMeta {
  final String conversationKey;
  final bool isFriend;
  final bool isBlocked;
  final bool isFrozen;
  final String frozenReason;
  final bool canSendFreeText;

  const PrivateThreadMeta({
    this.conversationKey = '',
    this.isFriend = true,
    this.isBlocked = false,
    this.isFrozen = false,
    this.frozenReason = '',
    this.canSendFreeText = true,
  });
}
