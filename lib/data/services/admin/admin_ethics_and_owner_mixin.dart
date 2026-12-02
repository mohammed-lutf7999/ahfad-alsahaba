import 'dart:async';

import 'package:flutter/foundation.dart';

import 'admin_service_base.dart';

/// Admin domain mixin for Dynamic Ethics Dictionary management, Pinned Diwan
/// notices, and Owner-Only Private & Guild Chat Audit Console RPCs (v1.4.0).
mixin AdminEthicsAndOwnerMixin on AdminServiceBase {
  @visibleForTesting
  Future<Map<String, dynamic>?> Function()? ethicsListFetcherOverride;

  @visibleForTesting
  Future<List<Map<String, dynamic>>> Function({
    required String query,
    required String filter,
    String? userId,
  })? ownerPrivateThreadsOverride;

  @visibleForTesting
  Future<List<Map<String, dynamic>>> Function({required String query})?
      ownerGuildChatsOverride;

  @protected
  void resetEthicsAndOwnerForTesting() {
    ethicsListFetcherOverride = null;
    ownerPrivateThreadsOverride = null;
    ownerGuildChatsOverride = null;
  }

  Future<Map<String, dynamic>?> listEthicsDictionary() async {
    if (ethicsListFetcherOverride != null) return ethicsListFetcherOverride!();
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client
        .rpc('admin_list_ethics_dictionary')
        .timeout(const Duration(seconds: 6));
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<Map<String, dynamic>?> manageEthicsWord({
    required String target,
    required String action,
    String word = '',
    String matchMode = 'exact_word',
    String dialectTag = 'general',
    String note = '',
    int? id,
  }) async {
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client.rpc(
      'admin_manage_ethics_word',
      params: {
        'p_target': target,
        'p_action': action,
        'p_word': word.trim(),
        'p_match_mode': matchMode,
        'p_dialect_tag': dialectTag,
        'p_note': note.trim(),
        if (id != null) 'p_id': id,
      },
    ).timeout(const Duration(seconds: 6));
    if (res is Map) {
      unawaited(broadcastControlPing(targetCode: 'ALL'));
      return Map<String, dynamic>.from(res);
    }
    return null;
  }

  Future<Map<String, dynamic>?> testEthicsText(String text) async {
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client.rpc(
      'admin_test_ethics_text',
      params: {'p_text': text},
    ).timeout(const Duration(seconds: 6));
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<List<Map<String, dynamic>>> ownerListPrivateConversations({
    String query = '',
    String filter = 'all',
    String? userId,
    int limit = 40,
    int offset = 0,
  }) async {
    if (ownerPrivateThreadsOverride != null) {
      return ownerPrivateThreadsOverride!(
        query: query,
        filter: filter,
        userId: userId,
      );
    }
    final client = supabaseClient;
    if (client == null) return const [];
    final res = await client.rpc(
      'owner_list_private_conversations',
      params: {
        'p_query': query.trim(),
        'p_filter': filter,
        if (userId != null && userId.trim().isNotEmpty)
          'p_user_id': userId.trim(),
        'p_limit': limit.clamp(1, 60),
        'p_offset': offset < 0 ? 0 : offset,
      },
    ).timeout(const Duration(seconds: 6));
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>?> ownerInspectPrivateConversation({
    required String conversationKey,
    String search = '',
    int limit = 80,
    int offset = 0,
  }) async {
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client.rpc(
      'owner_inspect_private_conversation',
      params: {
        'p_conversation_key': conversationKey,
        'p_search': search.trim(),
        'p_limit': limit.clamp(1, 120),
        'p_offset': offset < 0 ? 0 : offset,
      },
    ).timeout(const Duration(seconds: 6));
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<Map<String, dynamic>?> ownerModeratePrivateConversation({
    required String action,
    required String conversationKey,
    String? messageId,
    String? targetUserId,
    String reason = '',
  }) async {
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client.rpc(
      'owner_moderate_private_conversation',
      params: {
        'p_action': action,
        'p_conversation_key': conversationKey,
        if (messageId != null && messageId.isNotEmpty)
          'p_message_id': messageId,
        if (targetUserId != null && targetUserId.isNotEmpty)
          'p_target_user_id': targetUserId,
        'p_reason': reason.trim(),
      },
    ).timeout(const Duration(seconds: 6));
    if (res is Map &&
        action == 'deny_user_private_chat' &&
        targetUserId != null) {
      unawaited(
        broadcastControlPing(targetCode: 'SINGLE', targetUserId: targetUserId),
      );
    }
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<List<Map<String, dynamic>>> ownerListGuildChats({
    String query = '',
    int limit = 40,
  }) async {
    if (ownerGuildChatsOverride != null) {
      return ownerGuildChatsOverride!(query: query);
    }
    final client = supabaseClient;
    if (client == null) return const [];
    final res = await client.rpc(
      'owner_list_guild_chats',
      params: {'p_query': query.trim(), 'p_limit': limit.clamp(1, 60)},
    ).timeout(const Duration(seconds: 6));
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>?> ownerInspectGuildChat({
    required String guildId,
    int limit = 80,
  }) async {
    final client = supabaseClient;
    if (client == null) return null;
    final res = await client.rpc(
      'owner_inspect_guild_chat',
      params: {'p_guild_id': guildId, 'p_limit': limit.clamp(1, 100)},
    ).timeout(const Duration(seconds: 6));
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }
}
