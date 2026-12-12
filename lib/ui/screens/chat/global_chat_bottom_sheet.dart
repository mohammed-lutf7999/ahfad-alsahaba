import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/chat_message_model.dart';
import '../../../data/services/app_control_service.dart';
import '../../../data/services/chat_service.dart';
import '../../../data/services/friends_and_dm_service.dart';
import '../../widgets/top_notification.dart';
import '../multiplayer/private_room_lobby_screen.dart';
import 'widgets/chat_bubble_widget.dart';
import 'widgets/chat_challenge_joiner.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/chat_sheet_chrome.dart';
import 'widgets/chat_v2_banners.dart';

/// Modal bottom sheet for «ديوان الأحفاد 💬» live global chat (v2).
/// Opens the Realtime WebSocket channel strictly while visible and closes it
/// unconditionally inside `dispose()`.
class GlobalChatBottomSheet extends StatefulWidget {
  final String channel;

  const GlobalChatBottomSheet({super.key, this.channel = 'global'});

  static Future<void> show(BuildContext context, {String channel = 'global'}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GlobalChatBottomSheet(channel: channel),
    );
  }

  @override
  State<GlobalChatBottomSheet> createState() => _GlobalChatBottomSheetState();
}

class _GlobalChatBottomSheetState extends State<GlobalChatBottomSheet>
    with WidgetsBindingObserver {
  final ChatService _chat = ChatService.instance;
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  String? _inlineFeedback;
  ChatMessageModel? _replyingTo;
  bool _isJoiningInvite = false;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chat.addListener(_onChatUpdated);
    AppControlService.instance.addListener(_onControlUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chat.openChannel(widget.channel);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_chat.refreshOnResume());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_chat.pauseRealtime());
    }
  }

  void _onControlUpdated() {
    if (mounted) setState(() {});
  }

  void _onChatUpdated() {
    if (!mounted) return;
    final nextCount = _chat.messages.length;
    final shouldScroll = nextCount > _lastMessageCount &&
        (_lastMessageCount == 0 ||
            !_scrollCtrl.hasClients ||
            (_scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset) < 140 ||
            _chat.messages.last.userId == _chat.currentUserId);
    _lastMessageCount = nextCount;
    setState(() {});
    if (!shouldScroll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _chat.removeListener(_onChatUpdated);
    AppControlService.instance.removeListener(_onControlUpdated);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    unawaited(_chat.closeChannel());
    super.dispose();
  }

  Future<void> _handleReportMessage(ChatMessageModel msg) async {
    if (!_chat.isCurrentUserAuthenticated) {
      TopNotification.showWarning(context, 'سجّل الدخول للإبلاغ عن مخالفة');
      return;
    }
    final selected = await showChatReportReasonDialog(context);
    if (selected == null || !mounted) return;
    final ok = await _chat.reportMessage(msg.id, reason: selected);
    if (!mounted) return;
    TopNotification.showSuccess(
      context,
      ok ? 'تم استلام البلاغ للمراجعة ($selected) 🛡️' : 'تعذر إرسال البلاغ حالياً',
    );
  }

  Future<void> _handleAddFriend(ChatMessageModel msg) async {
    unawaited(HapticService.instance.tap());
    final err = await FriendsAndDmService.instance.sendFriendRequest(
      userId: msg.userId,
    );
    if (!mounted) return;
    if (err != null) {
      TopNotification.showError(context, err);
    } else {
      TopNotification.showSuccess(
        context,
        'تم إرسال طلب الصداقة إلى ${msg.displayName} 🤝',
      );
    }
  }

  Future<void> _handleBlockUser(ChatMessageModel msg) async {
    unawaited(HapticService.instance.tap());
    final ok = await _chat.blockUser(msg.userId);
    if (!mounted) return;
    if (ok) {
      TopNotification.showSuccess(
        context,
        'تم حظر رسائل ${msg.displayName} بصمت 🚫',
      );
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text;
    setState(() => _inlineFeedback = null);
    final err = await _chat.sendMessage(
      text,
      channel: widget.channel,
      replyToId: _replyingTo?.id,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _inlineFeedback = err);
    } else {
      unawaited(SoundService().playClick());
      unawaited(HapticService.instance.tap());
      _msgCtrl.clear();
      setState(() => _replyingTo = null);
    }
  }

  Future<void> _createAndShareChallenge() async {
    unawaited(SoundService().playClick());
    setState(() => _inlineFeedback = null);
    final res = await _chat.sendChallengeInvite(channel: widget.channel);
    if (!mounted) return;
    if (!res.success || res.matchId == null) {
      setState(
        () => _inlineFeedback = res.error ?? 'تعذر إطلاق التحدي من الديوان',
      );
      return;
    }
    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrivateRoomLobbyScreen(roomResult: res),
      ),
    );
  }

  Future<void> _joinChallengeInvite(ChatMessageModel msg) async {
    final code = msg.inviteRoomCode;
    if (code == null || _isJoiningInvite) return;
    unawaited(SoundService().playClick());
    setState(() {
      _isJoiningInvite = true;
      _inlineFeedback = null;
    });
    try {
      final err = await joinChatChallengeRoom(
        context,
        roomCode: code,
        fallbackOpponentName: msg.displayName,
        fallbackAvatarIndex: msg.avatarIndex,
        popCurrentBeforePush: true,
      );
      if (mounted && err != null) {
        setState(() => _inlineFeedback = err);
      }
    } finally {
      if (mounted) setState(() => _isJoiningInvite = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final control = AppControlService.instance;
    final isAdmin = control.isAdminNotifier.value;
    final diwanEnabled = control.isFeatureEnabled('diwan_chat');
    final friendsEnabled = control.isFeatureEnabled('friendships');
    final perms = control.playerPermissionsNotifier.value;
    final canWriteInDiwan = isAdmin ||
        (diwanEnabled && !perms.isEffectivelyDiwanMutedNow);
    final pinnedNotice =
        control.releaseConfigNotifier.value.pinnedDiwanNotice.trim();
    final myUid = _chat.currentUserId;
    final media = MediaQuery.of(context);
    final sheetHeight = (media.size.height * 0.84).clamp(380.0, 700.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: Container(
          height: sheetHeight,
          decoration: BoxDecoration(
            gradient: customTheme.backgroundGradient,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border.all(
              color: accent.withValues(alpha: 0.45),
              width: 1.4,
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                ChatSheetHeader(
                  showChallengeButton: diwanEnabled &&
                      control.isFeatureEnabled('private_rooms') &&
                      _chat.isCurrentUserAuthenticated &&
                      canWriteInDiwan,
                  isSending: _chat.isSending,
                  onChallenge: _createAndShareChallenge,
                  onClose: () => Navigator.of(context).pop(),
                ),
                if (pinnedNotice.isNotEmpty && diwanEnabled)
                  ChatPinnedNoticeBanner(notice: pinnedNotice),
                if (!diwanEnabled)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'ديوان الأحفاد متوقف مؤقتاً من الإدارة.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.white70,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  )
                else ...[
                  Expanded(
                    child: _chat.isLoading && _chat.messages.isEmpty
                        ? Center(child: CircularProgressIndicator(color: accent))
                        : _chat.messages.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    'ابدأ التحية في ديوان الأحفاد!\n«السلام عليكم ورحمة الله»',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      color: Colors.white.withValues(alpha: 0.72),
                                      fontSize: 14,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                                itemCount: _chat.messages.length,
                                itemBuilder: (context, index) {
                                  final msg = _chat.messages[index];
                                  final isMine =
                                      myUid != null && msg.userId == myUid;
                                  return ChatBubbleWidget(
                                    message: msg,
                                    isMine: isMine,
                                    isAdmin: isAdmin,
                                    currentUserId: myUid,
                                    onJoinChallenge: msg.isChallengeInvite
                                        ? () => _joinChallengeInvite(msg)
                                        : null,
                                    onReply: canWriteInDiwan
                                        ? () => setState(() => _replyingTo = msg)
                                        : null,
                                    onToggleReaction:
                                        _chat.isCurrentUserAuthenticated
                                            ? (emoji) =>
                                                _chat.toggleReaction(msg.id, emoji)
                                            : null,
                                    onAddFriend:
                                        (!isMine &&
                                                friendsEnabled &&
                                                _chat.isCurrentUserAuthenticated)
                                            ? () => _handleAddFriend(msg)
                                            : null,
                                    onBlockUser:
                                        (!isMine &&
                                                _chat.isCurrentUserAuthenticated)
                                            ? () => _handleBlockUser(msg)
                                            : null,
                                    onReport: () => _handleReportMessage(msg),
                                    onAdminDelete: () => _chat.adminModerate(
                                      action: 'delete_message',
                                      messageId: msg.id,
                                      reason: 'حذف من المشرف',
                                    ),
                                    onAdminMute: () => _chat.adminModerate(
                                      action: 'mute_user',
                                      targetUserId: msg.userId,
                                      reason: 'كتم إداري 24 ساعة',
                                    ),
                                  );
                                },
                              ),
                  ),
                  if (_replyingTo != null)
                    ChatReplyPreviewBar(
                      replyingTo: _replyingTo!,
                      onCancel: () => setState(() => _replyingTo = null),
                    ),
                  if (_inlineFeedback != null)
                    ChatInlineFeedbackBar(message: _inlineFeedback!),
                  ChatInputBar(
                    controller: _msgCtrl,
                    isAuthenticated: _chat.isCurrentUserAuthenticated,
                    isSending: _chat.isSending,
                    onSend: _send,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
