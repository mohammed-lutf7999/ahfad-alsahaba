import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/profanity_filter.dart';
import '../models/social_chat_models.dart';
import 'app_control_service.dart';
import 'multiplayer_service.dart';

/// Ultra-frugal Friendships & Mutual 1-to-1 Private Chat service (v1.4.0).
///
/// Realtime budget guarantee:
/// - ZERO Realtime connections in `HomeScreen` or `FriendsHubScreen`.
/// - Opens ONE `postgres_changes` channel strictly inside `openConversation()`
///   (while `PrivateChatScreen` is active) and removes it immediately in
///   `closeConversation()` (`PrivateChatScreen.dispose()`).
class FriendsAndDmService extends ChangeNotifier {
  static final FriendsAndDmService instance = FriendsAndDmService._();
  FriendsAndDmService._();

  FriendsHubSnapshot _hub = const FriendsHubSnapshot();
  List<PrivateConversationSummary> _conversations = const [];
  final List<PrivateMessageItem> _activeMessages = [];
  PrivateThreadMeta _activeThreadMeta = const PrivateThreadMeta();
  String? _activeOtherUserId;
  RealtimeChannel? _dmChannel;
  Timer? _reconnectTimer;

  bool _isLoadingHub = false;
  bool _isLoadingThread = false;
  bool _isRefreshingThreadSilently = false;
  bool _isSending = false;
  String? _lastError;
  DateTime? _lastSentAt;

  @visibleForTesting
  Future<Map<String, dynamic>> Function()? hubFetcherOverride;

  @visibleForTesting
  Future<List<Map<String, dynamic>>> Function()? conversationsFetcherOverride;

  @visibleForTesting
  Future<Map<String, dynamic>> Function(String otherUserId)? threadFetcherOverride;

  @visibleForTesting
  Future<Map<String, dynamic>> Function({
    required String receiverId,
    required String content,
    required String messageKind,
    required Map<String, dynamic> metadata,
  })? sendPrivateMessageOverride;

  @visibleForTesting
  bool? isAuthenticatedOverride;

  @visibleForTesting
  String? currentUserIdOverride;

  FriendsHubSnapshot get hub => _hub;
  List<PrivateConversationSummary> get conversations => _conversations;
  List<PrivateMessageItem> get activeMessages =>
      List.unmodifiable(_activeMessages);
  PrivateThreadMeta get activeThreadMeta => _activeThreadMeta;
  bool get isLoadingHub => _isLoadingHub;
  bool get isLoadingThread => _isLoadingThread;
  bool get isSending => _isSending;
  String? get lastError => _lastError;
  bool get hasActiveRealtimeChannel => _dmChannel != null;
  bool get hasPendingReconnectTimer => _reconnectTimer?.isActive ?? false;

  int get totalUnreadCount =>
      _conversations.fold<int>(0, (sum, c) => sum + c.unreadCount) +
      _hub.incomingRequests.length;

  SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get isAuthenticated {
    if (isAuthenticatedOverride != null) return isAuthenticatedOverride!;
    return _safeClient()?.auth.currentUser != null;
  }

  String? get currentUserId =>
      currentUserIdOverride ?? _safeClient()?.auth.currentUser?.id;

  bool _isRunningUnderFlutterTest() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    hubFetcherOverride = null;
    conversationsFetcherOverride = null;
    threadFetcherOverride = null;
    sendPrivateMessageOverride = null;
    isAuthenticatedOverride = null;
    currentUserIdOverride = null;
    _hub = const FriendsHubSnapshot();
    _conversations = const [];
    _activeMessages.clear();
    _activeThreadMeta = const PrivateThreadMeta();
    _activeOtherUserId = null;
    _dmChannel = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _isLoadingHub = false;
    _isLoadingThread = false;
    _isRefreshingThreadSilently = false;
    _isSending = false;
    _lastError = null;
    _lastSentAt = null;
  }

  /// Clears all cached social state & closes any open DM Realtime channel.
  /// Must be called on Sign-Out, Account Deletion, and Profile Reset.
  Future<void> clearLocalState() async {
    await closeConversation();
    _hub = const FriendsHubSnapshot();
    _conversations = const [];
    _activeMessages.clear();
    _activeThreadMeta = const PrivateThreadMeta();
    _lastError = null;
    _lastSentAt = null;
    notifyListeners();
  }

  /// Loads friends, pending requests, blocked users, and O(1) conversation list.
  /// Strictly RPC-based (ZERO Realtime subscriptions).
  Future<void> loadFriendsAndConversations() async {
    if (!isAuthenticated) {
      _hub = const FriendsHubSnapshot();
      _conversations = const [];
      notifyListeners();
      return;
    }
    _isLoadingHub = true;
    _lastError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _fetchHubRaw(),
        _fetchConversationsRaw(),
      ]);
      final hubRaw = results[0] as Map<String, dynamic>?;
      final convsRaw = results[1] as List<Map<String, dynamic>>;

      if (hubRaw != null) {
        _hub = FriendsHubSnapshot.fromJson(hubRaw);
        AppControlService.instance.setLocalAllowPrivateMessages(
          _hub.allowPrivateMessagesFromFriends,
        );
      }
      _conversations = convsRaw
          .map(PrivateConversationSummary.fromJson)
          .toList(growable: false);
    } catch (e) {
      _lastError = 'تعذر تحميل قائمة الأصدقاء والمحادثات';
      debugPrint('FriendsAndDmService loadHub notice: $e');
    } finally {
      _isLoadingHub = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> _fetchHubRaw() async {
    if (hubFetcherOverride != null) {
      return hubFetcherOverride!().timeout(const Duration(seconds: 6));
    }
    final client = _safeClient();
    if (client == null) return null;
    final res = await client
        .rpc('list_friends_and_requests')
        .timeout(const Duration(seconds: 6));
    return res is Map ? Map<String, dynamic>.from(res) : null;
  }

  Future<List<Map<String, dynamic>>> _fetchConversationsRaw() async {
    if (conversationsFetcherOverride != null) {
      return conversationsFetcherOverride!().timeout(const Duration(seconds: 6));
    }
    final client = _safeClient();
    if (client == null) return const [];
    final res = await client.rpc(
      'list_my_private_conversations',
      params: {'p_limit': 30},
    ).timeout(const Duration(seconds: 6));
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<String?> sendFriendRequest({String? playerCode, String? userId}) async {
    if (!isAuthenticated) {
      return 'يلزم تسجيل الدخول بحساب Google لإرسال طلب صداقة';
    }
    if (!AppControlService.instance.isFeatureEnabled('friendships')) {
      return 'نظام الصداقات متوقف مؤقتاً من الإدارة';
    }
    final client = _safeClient();
    if (client == null) return 'الاتصال غير متاح حالياً';
    try {
      await client.rpc(
        'send_friend_request',
        params: {
          if (playerCode != null && playerCode.trim().isNotEmpty)
            'p_target_code': playerCode.trim().toUpperCase(),
          if (userId != null && userId.trim().isNotEmpty)
            'p_target_user_id': userId.trim(),
        },
      ).timeout(const Duration(seconds: 6));
      await loadFriendsAndConversations();
      return null;
    } catch (e) {
      return _friendlyError(e, 'تعذر إرسال طلب الصداقة');
    }
  }

  Future<String?> respondFriendRequest(String friendshipId, String action) async {
    final client = _safeClient();
    if (client == null) return 'الاتصال غير متاح حالياً';
    try {
      await client.rpc(
        'respond_friend_request',
        params: {'p_friendship_id': friendshipId, 'p_action': action},
      ).timeout(const Duration(seconds: 6));
      await loadFriendsAndConversations();
      return null;
    } catch (e) {
      return _friendlyError(e, 'تعذر تنفيذ الطلب');
    }
  }

  Future<String?> toggleUserBlock(String targetUserId) async {
    final client = _safeClient();
    if (client == null) return 'الاتصال غير متاح حالياً';
    try {
      await client.rpc(
        'toggle_user_block',
        params: {'p_target_user_id': targetUserId},
      ).timeout(const Duration(seconds: 6));
      await loadFriendsAndConversations();
      return null;
    } catch (e) {
      return _friendlyError(e, 'تعذر تحديث حالة الحظر');
    }
  }

  Future<String?> setAllowPrivateMessagesPreference(bool allow) async {
    final client = _safeClient();
    if (client == null) return 'الاتصال غير متاح حالياً';
    try {
      await client.rpc(
        'set_private_messages_preference',
        params: {'p_allow': allow},
      ).timeout(const Duration(seconds: 6));
      AppControlService.instance.setLocalAllowPrivateMessages(allow);
      _hub = FriendsHubSnapshot(
        friends: _hub.friends,
        incomingRequests: _hub.incomingRequests,
        outgoingRequests: _hub.outgoingRequests,
        blockedUsers: _hub.blockedUsers,
        allowPrivateMessagesFromFriends: allow,
      );
      notifyListeners();
      return null;
    } catch (e) {
      return _friendlyError(e, 'تعذر حفظ إعداد الرسائل الخاصة');
    }
  }

  /// Opens a 1-to-1 private conversation on demand, marks messages read,
  /// and subscribes to ONE filtered Realtime channel closed in `closeConversation()`.
  Future<void> openConversation(String otherUserId) async {
    if (_activeOtherUserId != otherUserId) {
      await closeConversation();
    }
    _activeOtherUserId = otherUserId;
    _isLoadingThread = true;
    _lastError = null;
    notifyListeners();

    try {
      Map<String, dynamic>? raw;
      if (threadFetcherOverride != null) {
        raw = await threadFetcherOverride!(otherUserId)
            .timeout(const Duration(seconds: 6));
      } else {
        final client = _safeClient();
        if (client != null) {
          final res = await client.rpc(
            'get_private_conversation_messages',
            params: {'p_other_user_id': otherUserId, 'p_limit': 50},
          ).timeout(const Duration(seconds: 6));
          if (res is Map) raw = Map<String, dynamic>.from(res);
        }
      }

      if (_activeOtherUserId != otherUserId) return;
      if (raw != null) {
        final convKey = (raw['conversation_key'] ?? '').toString();
        _activeThreadMeta = PrivateThreadMeta(
          conversationKey: convKey,
          isFriend: raw['is_friend'] as bool? ?? false,
          isBlocked: raw['is_blocked'] as bool? ?? false,
          isFrozen: raw['is_frozen'] as bool? ?? false,
          frozenReason: (raw['frozen_reason'] ?? '').toString(),
          canSendFreeText: raw['can_send_free_text'] as bool? ?? true,
        );
        final msgsRaw = raw['messages'];
        _activeMessages
          ..clear()
          ..addAll(
            msgsRaw is List
                ? msgsRaw
                    .whereType<Map>()
                    .map((m) => PrivateMessageItem.fromJson(Map<String, dynamic>.from(m)))
                : const <PrivateMessageItem>[],
          );

        if (convKey.isNotEmpty) {
          _subscribeConversationRealtime(convKey);
          unawaited(_markConversationRead(otherUserId));
        }
      }
    } catch (e) {
      _lastError = _friendlyError(e, 'تعذر فتح المحادثة الخاصة');
      debugPrint('FriendsAndDmService openConversation notice: $e');
    } finally {
      _isLoadingThread = false;
      notifyListeners();
    }
  }

  /// Processes an incoming Realtime `private_messages` INSERT or UPDATE record.
  @visibleForTesting
  void handleIncomingRealtimeRecord(
    Map<String, dynamic> record, {
    bool isUpdate = false,
  }) {
    if (record.isEmpty) return;
    final item = PrivateMessageItem.fromJson(Map<String, dynamic>.from(record));
    if (item.id.isEmpty) return;
    if (item.isDeletedByAdmin) {
      if (isUpdate) {
        _activeMessages.removeWhere((m) => m.id == item.id);
        notifyListeners();
      }
      return;
    }
    _upsertActiveMessage(item);
    if (!isUpdate &&
        item.receiverId == currentUserId &&
        _activeOtherUserId != null) {
      unawaited(_markConversationRead(_activeOtherUserId!));
    }
  }

  void _subscribeConversationRealtime(String conversationKey) {
    if (threadFetcherOverride != null) return;
    if (_isRunningUnderFlutterTest()) return;
    if (!AppControlService.instance.isFeatureEnabled('private_chat')) return;
    final client = _safeClient();
    if (client == null || _dmChannel != null) return;

    try {
      final ch = client.channel('pm_$conversationKey');
      ch
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'private_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'conversation_key',
              value: conversationKey,
            ),
            callback: (payload) => handleIncomingRealtimeRecord(
              payload.newRecord,
              isUpdate: false,
            ),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'private_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'conversation_key',
              value: conversationKey,
            ),
            callback: (payload) => handleIncomingRealtimeRecord(
              payload.newRecord,
              isUpdate: true,
            ),
          )
          .subscribe((status, error) {
            if (_activeThreadMeta.conversationKey != conversationKey ||
                _activeOtherUserId == null) {
              return;
            }
            if (status == RealtimeSubscribeStatus.subscribed) {
              _reconnectTimer?.cancel();
              _reconnectTimer = null;
            } else if (status == RealtimeSubscribeStatus.channelError ||
                status == RealtimeSubscribeStatus.timedOut ||
                status == RealtimeSubscribeStatus.closed) {
              debugPrint(
                'FriendsAndDmService Realtime status=$status: $error',
              );
              _scheduleReconnect(conversationKey);
            }
          });
      _dmChannel = ch;
    } catch (e) {
      debugPrint('FriendsAndDmService realtime subscribe notice: $e');
      _scheduleReconnect(conversationKey);
    }
  }

  void _scheduleReconnect(String conversationKey) {
    if (_activeOtherUserId == null ||
        _activeThreadMeta.conversationKey != conversationKey) {
      return;
    }
    if (_reconnectTimer?.isActive ?? false) return;
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      _reconnectTimer = null;
      if (_activeOtherUserId == null ||
          _activeThreadMeta.conversationKey != conversationKey) {
        return;
      }
      unawaited(refreshActiveConversationOnResume(forceResubscribe: true));
    });
  }

  /// Temporarily detaches the DM WebSocket while backgrounded or inside a match,
  /// conserving Supabase Free Plan concurrent connection slots.
  Future<void> pauseRealtime() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final ch = _dmChannel;
    _dmChannel = null;
    if (ch == null) return;
    try {
      await _safeClient()?.removeChannel(ch);
    } catch (e) {
      debugPrint('FriendsAndDmService pauseRealtime notice: $e');
    }
  }

  /// Silently catches up missed private messages on app resume / network recovery
  /// and restores the Realtime subscription without flashing a loading spinner.
  Future<void> refreshActiveConversationOnResume({
    bool forceResubscribe = false,
  }) async {
    final otherUserId = _activeOtherUserId;
    if (otherUserId == null || _isRefreshingThreadSilently) return;
    _isRefreshingThreadSilently = true;
    try {
      if (forceResubscribe) {
        await pauseRealtime();
      }
      Map<String, dynamic>? raw;
      if (threadFetcherOverride != null) {
        raw = await threadFetcherOverride!(otherUserId)
            .timeout(const Duration(seconds: 6));
      } else {
        final client = _safeClient();
        if (client != null) {
          final res = await client.rpc(
            'get_private_conversation_messages',
            params: {'p_other_user_id': otherUserId, 'p_limit': 50},
          ).timeout(const Duration(seconds: 6));
          if (res is Map) raw = Map<String, dynamic>.from(res);
        }
      }
      if (_activeOtherUserId != otherUserId || raw == null) return;
      final convKey = (raw['conversation_key'] ?? '').toString();
      _activeThreadMeta = PrivateThreadMeta(
        conversationKey: convKey,
        isFriend: raw['is_friend'] as bool? ?? false,
        isBlocked: raw['is_blocked'] as bool? ?? false,
        isFrozen: raw['is_frozen'] as bool? ?? false,
        frozenReason: (raw['frozen_reason'] ?? '').toString(),
        canSendFreeText: raw['can_send_free_text'] as bool? ?? true,
      );
      final msgsRaw = raw['messages'];
      _activeMessages
        ..clear()
        ..addAll(
          msgsRaw is List
              ? msgsRaw
                  .whereType<Map>()
                  .map(
                    (m) =>
                        PrivateMessageItem.fromJson(Map<String, dynamic>.from(m)),
                  )
              : const <PrivateMessageItem>[],
        );
      if (convKey.isNotEmpty) {
        if (_dmChannel == null) {
          _subscribeConversationRealtime(convKey);
        }
        unawaited(_markConversationRead(otherUserId));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('FriendsAndDmService refreshOnResume notice: $e');
    } finally {
      _isRefreshingThreadSilently = false;
    }
  }

  void _upsertActiveMessage(PrivateMessageItem item) {
    if (item.id.isEmpty) return;
    final idx = _activeMessages.indexWhere((m) => m.id == item.id);
    if (idx >= 0) {
      _activeMessages[idx] = item;
    } else {
      _activeMessages.add(item);
      if (_activeMessages.length > 100) {
        _activeMessages.removeRange(0, _activeMessages.length - 100);
      }
    }
    notifyListeners();
  }

  Future<void> _markConversationRead(String otherUserId) async {
    final client = _safeClient();
    if (client == null || threadFetcherOverride != null) return;
    try {
      await client.rpc(
        'mark_private_conversation_read',
        params: {'p_other_user_id': otherUserId},
      ).timeout(const Duration(seconds: 4));
    } catch (_) {
      // Non-critical background receipt.
    }
  }

  /// Detaches the DM Realtime channel immediately when exiting `PrivateChatScreen`.
  Future<void> closeConversation() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final ch = _dmChannel;
    _dmChannel = null;
    _activeOtherUserId = null;
    if (ch == null) return;
    try {
      await _safeClient()?.removeChannel(ch);
    } catch (e) {
      debugPrint('FriendsAndDmService closeConversation notice: $e');
    }
  }

  Future<String?> sendMessage({
    required String receiverId,
    required String content,
    String messageKind = 'text',
    Map<String, dynamic> metadata = const {},
  }) async {
    final control = AppControlService.instance;
    if (!control.isFeatureEnabled('private_chat')) {
      return 'المحادثات الخاصة متوقفة مؤقتاً من الإدارة';
    }
    if (messageKind == 'text' &&
        !control.isFeatureEnabled('private_chat_free_text')) {
      return 'الكتابة الحرة مقيدة؛ يمكنك استخدام العبارات الجاهزة أو الدعوات';
    }

    final dyn = control.releaseConfigNotifier.value.dynamicSettings;
    final validationErr = ProfanityFilter.validateMessage(
      content,
      maxChars: dyn.dmMaxChars,
    );
    if (validationErr != null) return validationErr;

    final now = DateTime.now().toUtc();
    if (_lastSentAt != null &&
        now.difference(_lastSentAt!).inSeconds < dyn.dmRateLimitSeconds) {
      return 'انتظر ${dyn.dmRateLimitSeconds} ثوانٍ قبل إرسال رسالة جديدة';
    }

    _isSending = true;
    notifyListeners();
    try {
      Map<String, dynamic>? row;
      if (sendPrivateMessageOverride != null) {
        row = await sendPrivateMessageOverride!(
          receiverId: receiverId,
          content: content.trim(),
          messageKind: messageKind,
          metadata: metadata,
        ).timeout(const Duration(seconds: 6));
      } else {
        final client = _safeClient();
        if (client == null) return 'الاتصال غير متاح حالياً';
        final res = await client.rpc(
          'send_private_message',
          params: {
            'p_receiver_id': receiverId,
            'p_content': content.trim(),
            'p_message_kind': messageKind,
            'p_metadata': metadata,
          },
        ).timeout(const Duration(seconds: 6));
        if (res is Map) row = Map<String, dynamic>.from(res);
      }

      _lastSentAt = now;
      if (row != null) {
        _upsertActiveMessage(PrivateMessageItem.fromJson(row));
      }
      return null;
    } catch (e) {
      return _friendlyError(e, 'تعذر إرسال الرسالة الخاصة');
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  /// Creates a real private room and sends an interactive challenge invite card.
  /// Pre-validates DM permissions, thread state, and rate limit BEFORE creating
  /// a private room to prevent orphaned match rows on blocked/throttled attempts.
  Future<PrivateRoomResult> sendChallengeInvite(String receiverId) async {
    final control = AppControlService.instance;
    if (!control.isFeatureEnabled('private_chat')) {
      return PrivateRoomResult(error: 'المحادثات الخاصة متوقفة مؤقتاً من الإدارة');
    }
    if (!control.isFeatureEnabled('private_rooms')) {
      return PrivateRoomResult(error: 'الغرف الخاصة متوقفة مؤقتاً من الإدارة');
    }
    if (_activeOtherUserId == receiverId) {
      if (_activeThreadMeta.isFrozen) {
        return PrivateRoomResult(error: 'تم تجميد هذه المحادثة من الإدارة');
      }
      if (_activeThreadMeta.isBlocked) {
        return PrivateRoomResult(error: 'تعذر إرسال الدعوة بسبب حالة الحظر');
      }
    }
    final dyn = control.releaseConfigNotifier.value.dynamicSettings;
    final now = DateTime.now().toUtc();
    if (_lastSentAt != null &&
        now.difference(_lastSentAt!).inSeconds < dyn.dmRateLimitSeconds) {
      return PrivateRoomResult(
        error: 'انتظر ${dyn.dmRateLimitSeconds} ثوانٍ قبل إرسال دعوة جديدة',
      );
    }

    final room = await MultiplayerService.instance.createPrivateRoom();
    if (!room.success || room.roomCode == null) {
      return PrivateRoomResult(
        error: room.error ?? 'تعذر إنشاء غرفة التحدي الخاصة',
      );
    }
    final err = await sendMessage(
      receiverId: receiverId,
      content: '⚔️ أدعوك لنزال معرفي خاص! رمز الغرفة #${room.roomCode}',
      messageKind: 'challenge_invite',
      metadata: {'room_code': room.roomCode},
    );
    if (err != null) {
      if (room.matchId != null) {
        unawaited(MultiplayerService.instance.cancelPrivateRoom(room.matchId!));
      }
      return PrivateRoomResult(error: err);
    }
    return room;
  }

  /// Sends an interactive guild join invite card in private chat.
  Future<String?> sendGuildInvite({
    required String receiverId,
    required String guildId,
    required String guildName,
  }) {
    return sendMessage(
      receiverId: receiverId,
      content: '🛡️ أدعوك للانضمام إلى كتيبتنا «$guildName»!',
      messageKind: 'guild_invite',
      metadata: {'guild_id': guildId, 'guild_name': guildName},
    );
  }

  Future<bool> reportMessage(
    String messageId, {
    String reason = 'مخالفة آداب المحادثة الخاصة',
  }) async {
    final client = _safeClient();
    if (client == null || !isAuthenticated) return false;
    try {
      await client.rpc(
        'report_private_message',
        params: {
          'p_message_id': messageId,
          'p_reason': reason.trim().isEmpty
              ? 'مخالفة آداب المحادثة الخاصة'
              : reason.trim(),
        },
      ).timeout(const Duration(seconds: 6));
      return true;
    } catch (e) {
      debugPrint('FriendsAndDmService report notice: $e');
      return false;
    }
  }

  String _friendlyError(Object e, String fallback) {
    final msg = e is PostgrestException ? e.message.trim() : e.toString().trim();
    if (msg.contains('الآداب') ||
        msg.contains('انتظر') ||
        msg.contains('تجميد') ||
        msg.contains('الأصدقاء') ||
        msg.contains('الحظر') ||
        msg.contains('أغلق') ||
        msg.contains('مغلقة') ||
        msg.contains('لم يتم العثور') ||
        msg.contains('منع') ||
        msg.contains('متوقف')) {
      return msg;
    }
    return fallback;
  }
}
