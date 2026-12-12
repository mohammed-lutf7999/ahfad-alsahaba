import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/chat_message_model.dart';
import '../../../data/services/app_control_service.dart';
import '../../../data/services/chat_service.dart';
import '../../widgets/top_notification.dart';
import '../multiplayer/private_room_lobby_screen.dart';
import 'widgets/chat_bubble_widget.dart';
import 'widgets/chat_challenge_joiner.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/chat_sheet_chrome.dart';
import 'widgets/chat_v2_banners.dart';

/// Private real-time chat room exclusively for members of a Guild/Tribe (`guild_<id>`).
/// Opens Realtime ONLY while mounted and closes immediately inside `dispose()`.
class GuildChatScreen extends StatefulWidget {
  final String guildId;
  final String guildName;

  const GuildChatScreen({
    super.key,
    required this.guildId,
    required this.guildName,
  });

  @override
  State<GuildChatScreen> createState() => _GuildChatScreenState();
}

class _GuildChatScreenState extends State<GuildChatScreen>
    with WidgetsBindingObserver {
  final ChatService _chat = ChatService.instance;
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  ChatMessageModel? _replyingTo;
  String? _inlineError;
  bool _isJoiningInvite = false;
  int _lastMessageCount = 0;

  String get _channelKey => 'guild_${widget.guildId}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chat.addListener(_onChatUpdated);
    AppControlService.instance.addListener(_onControlUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chat.openChannel(_channelKey);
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

  Future<void> _send() async {
    setState(() => _inlineError = null);
    final err = await _chat.sendMessage(
      _msgCtrl.text,
      channel: _channelKey,
      replyToId: _replyingTo?.id,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _inlineError = err);
    } else {
      unawaited(SoundService().playClick());
      unawaited(HapticService.instance.tap());
      _msgCtrl.clear();
      setState(() => _replyingTo = null);
    }
  }

  Future<void> _createGuildChallenge() async {
    unawaited(HapticService.instance.tap());
    setState(() => _inlineError = null);
    final res = await _chat.sendChallengeInvite(channel: _channelKey);
    if (!mounted) return;
    if (!res.success || res.matchId == null) {
      setState(() => _inlineError = res.error ?? 'تعذر إطلاق التحدي في الكتيبة');
      return;
    }
    await _chat.pauseRealtime();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrivateRoomLobbyScreen(roomResult: res),
      ),
    );
    if (mounted) unawaited(_chat.refreshOnResume());
  }

  Future<void> _joinChallenge(ChatMessageModel msg) async {
    final code = msg.inviteRoomCode;
    if (code == null || _isJoiningInvite) return;
    setState(() => _isJoiningInvite = true);
    try {
      await _chat.pauseRealtime();
      if (!mounted) return;
      final err = await joinChatChallengeRoom(
        context,
        roomCode: code,
        fallbackOpponentName: msg.displayName,
        fallbackAvatarIndex: msg.avatarIndex,
      );
      if (mounted) {
        if (err != null) setState(() => _inlineError = err);
        unawaited(_chat.refreshOnResume());
      }
    } finally {
      if (mounted) setState(() => _isJoiningInvite = false);
    }
  }

  Future<void> _report(ChatMessageModel msg) async {
    final reason = await showChatReportReasonDialog(context);
    if (reason == null || !mounted) return;
    final ok = await _chat.reportMessage(msg.id, reason: reason);
    if (!mounted) return;
    TopNotification.showSuccess(
      context,
      ok ? 'تم إرسال البلاغ للمراجعة 🛡️' : 'تعذر إرسال البلاغ حالياً',
    );
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final control = AppControlService.instance;
    final enabled = control.isFeatureEnabled('guild_chat');
    final isAdmin = control.isAdminNotifier.value;
    final perms = control.playerPermissionsNotifier.value;
    final canLaunchChallenge = enabled &&
        control.isFeatureEnabled('private_rooms') &&
        _chat.isCurrentUserAuthenticated &&
        (isAdmin || !perms.isEffectivelyDiwanMutedNow);
    final myUid = _chat.currentUserId;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ديوان كتيبة ${widget.guildName} 🛡️',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: accent,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'دردشة خاصة بأعضاء الكتيبة فقط (تحذف تلقائياً بعد 24 ساعة)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canLaunchChallenge)
                        IconButton(
                          tooltip: 'إطلاق تحدٍ لأعضاء الكتيبة',
                          onPressed: _chat.isSending ? null : _createGuildChallenge,
                          icon: Icon(
                            Icons.sports_kabaddi_rounded,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!enabled)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'دردشة الكتائب متوقفة مؤقتاً من الإدارة 🔒',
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
                                child: Text(
                                  _chat.lastError ??
                                      'لا توجد رسائل بعد في ديوان الكتيبة.\nابدأ بالتخطيط لمعركة الجمعة! ⚔️',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    color: Colors.white70,
                                    fontSize: 13.5,
                                    height: 1.6,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                                itemCount: _chat.messages.length,
                                itemBuilder: (_, idx) {
                                  final msg = _chat.messages[idx];
                                  final isMine =
                                      myUid != null && msg.userId == myUid;
                                  return ChatBubbleWidget(
                                    message: msg,
                                    isMine: isMine,
                                    isAdmin: isAdmin,
                                    currentUserId: myUid,
                                    onJoinChallenge: msg.isChallengeInvite
                                        ? () => _joinChallenge(msg)
                                        : null,
                                    onReply: () =>
                                        setState(() => _replyingTo = msg),
                                    onToggleReaction: (e) =>
                                        _chat.toggleReaction(msg.id, e),
                                    onReport: () => _report(msg),
                                    onAdminDelete: () => _chat.adminModerate(
                                      action: 'delete_message',
                                      messageId: msg.id,
                                      reason: 'حذف إداري من ديوان الكتيبة',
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
                  if (_inlineError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                      child: Text(
                        _inlineError!,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.amberAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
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
