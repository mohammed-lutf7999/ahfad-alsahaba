/// Curated polite chivalric phrases shared inside Versus, Diwan & Private Chats.
class QuickChivalricPhrases {
  QuickChivalricPhrases._();

  static const List<String> all = [
    'السلام عليكم ورحمة الله',
    'تحدٍ مبارك وبالتوفيق يا أخي',
    'ما شاء الله، إجابة ذكية!',
    'جزاك الله خيراً، جولة ممتعة',
  ];

  static const List<String> reactions = ['👍', '⚔️', '🤲', '🌟'];
}

class ChatMessageModel {
  final String id;
  final String userId;
  final String? playerCode;
  final String displayName;
  final int avatarIndex;
  final String userRank;
  final String content;
  final String channel;
  final String messageKind; // 'text' | 'challenge_invite' | 'guild_invite'
  final String? inviteRoomCode;
  final String? replyToId;
  final String? replyPreview;
  final String? guildInviteId;
  final DateTime? expiresAt;
  final Map<String, List<String>> reactionsSummary;
  final DateTime createdAt;

  const ChatMessageModel({
    required this.id,
    required this.userId,
    this.playerCode,
    required this.displayName,
    this.avatarIndex = 0,
    this.userRank = 'فارس',
    required this.content,
    this.channel = 'global',
    this.messageKind = 'text',
    this.inviteRoomCode,
    this.replyToId,
    this.replyPreview,
    this.guildInviteId,
    this.expiresAt,
    this.reactionsSummary = const {},
    required this.createdAt,
  });

  bool get isChallengeInvite =>
      messageKind == 'challenge_invite' &&
      inviteRoomCode != null &&
      inviteRoomCode!.trim().length == 6;

  bool get isGuildInvite =>
      messageKind == 'guild_invite' &&
      guildInviteId != null &&
      guildInviteId!.trim().isNotEmpty;

  bool get hasReply =>
      replyPreview != null && replyPreview!.trim().isNotEmpty;

  static Map<String, List<String>> parseReactions(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, List<String>>{};
    for (final entry in raw.entries) {
      final listRaw = entry.value;
      if (listRaw is List) {
        final uids = listRaw
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
        if (uids.isNotEmpty) {
          out[entry.key.toString()] = uids;
        }
      }
    }
    return out;
  }

  ChatMessageModel copyWith({Map<String, List<String>>? reactionsSummary}) {
    return ChatMessageModel(
      id: id,
      userId: userId,
      playerCode: playerCode,
      displayName: displayName,
      avatarIndex: avatarIndex,
      userRank: userRank,
      content: content,
      channel: channel,
      messageKind: messageKind,
      inviteRoomCode: inviteRoomCode,
      replyToId: replyToId,
      replyPreview: replyPreview,
      guildInviteId: guildInviteId,
      expiresAt: expiresAt,
      reactionsSummary: reactionsSummary ?? this.reactionsSummary,
      createdAt: createdAt,
    );
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      playerCode: json['player_code']?.toString(),
      displayName: (json['display_name'] ?? 'فارس').toString(),
      avatarIndex: (json['avatar_index'] as num?)?.toInt() ?? 0,
      userRank: (json['user_rank'] ?? 'فارس').toString(),
      content: (json['content'] ?? '').toString(),
      channel: (json['channel'] ?? 'global').toString(),
      messageKind: (json['message_kind'] ?? 'text').toString(),
      inviteRoomCode: json['invite_room_code']?.toString(),
      replyToId: json['reply_to_id']?.toString(),
      replyPreview: json['reply_preview']?.toString(),
      guildInviteId: json['guild_invite_id']?.toString(),
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      reactionsSummary: parseReactions(json['reactions_summary']),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'player_code': playerCode,
        'display_name': displayName,
        'avatar_index': avatarIndex,
        'user_rank': userRank,
        'content': content,
        'channel': channel,
        'message_kind': messageKind,
        'invite_room_code': inviteRoomCode,
        'reply_to_id': replyToId,
        'reply_preview': replyPreview,
        'guild_invite_id': guildInviteId,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'reactions_summary': reactionsSummary,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}
