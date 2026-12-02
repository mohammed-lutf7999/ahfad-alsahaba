import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/haptic_service.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/models/social_chat_models.dart';
import '../../../data/services/app_control_service.dart';
import '../../../data/services/friends_and_dm_service.dart';
import '../../../data/services/guild_service.dart';
import '../../../data/services/multiplayer_service.dart';
import '../../widgets/top_notification.dart';
import '../chat/widgets/chat_sheet_chrome.dart';
import '../multiplayer/online_game_screen.dart';
import '../multiplayer/private_room_lobby_screen.dart';
import 'widgets/private_chat_bubble.dart';
import 'widgets/private_chat_chrome.dart';

/// 1-to-1 mutual-friend Private Chat screen (v1.4.0).
/// Opens ONE filtered Realtime channel strictly while visible and releases it
/// unconditionally inside `dispose()`.
class PrivateChatScreen extends StatefulWidget {
  final String otherUserId;
  final String otherDisplayName;
  final String? otherPlayerCode;

  const PrivateChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherDisplayName,
    this.otherPlayerCode,
  });

  @override
  State<PrivateChatScreen> createState() => _PrivateChatScreenState();
}

class _PrivateChatScreenState extends State<PrivateChatScreen> {
  final FriendsAndDmService _dm = FriendsAndDmService.instance;
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  String? _inlineError;
  bool _joiningRoom = false;

  @override
  void initState() {
    super.initState();
    _dm.addListener(_onUpdated);
    AppControlService.instance.addListener(_onUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dm.openConversation(widget.otherUserId);
    });
  }

  void _onUpdated() {
    if (!mounted) return;
    setState(() {});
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
    _dm.removeListener(_onUpdated);
    AppControlService.instance.removeListener(_onUpdated);
    _ctrl.dispose();
    _scrollCtrl.dispose();
    unawaited(_dm.closeConversation());
    super.dispose();
  }

  Future<void> _sendText({String? quickPhrase}) async {
    final text = quickPhrase ?? _ctrl.text;
    setState(() => _inlineError = null);
    final err = await _dm.sendMessage(
      receiverId: widget.otherUserId,
      content: text,
      messageKind: quickPhrase != null ? 'quick_phrase' : 'text',
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _inlineError = err);
    } else {
      unawaited(SoundService().playClick());
      unawaited(HapticService.instance.tap());
      if (quickPhrase == null) _ctrl.clear();
    }
  }

  Future<void> _sendChallengeInvite() async {
    unawaited(HapticService.instance.tap());
    setState(() => _inlineError = null);
    final res = await _dm.sendChallengeInvite(widget.otherUserId);
    if (!mounted) return;
    if (!res.success || res.matchId == null) {
      setState(() => _inlineError = res.error ?? 'تعذر إرسال دعوة النزال');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrivateRoomLobbyScreen(roomResult: res)),
    );
  }

  Future<void> _sendGuildInvite() async {
    final myGuild = GuildService.instance.overview.myGuild;
    if (myGuild == null) {
      TopNotification.showWarning(
        context,
        'انضم لكتيبة أو أسّس كتيبة أولاً لإرسال دعوة للانضمام 🛡️',
      );
      return;
    }
    unawaited(HapticService.instance.tap());
    final err = await _dm.sendGuildInvite(
      receiverId: widget.otherUserId,
      guildId: myGuild.id,
      guildName: myGuild.name,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _inlineError = err);
    } else {
      TopNotification.showSuccess(context, 'تم إرسال دعوة الكتيبة 🛡️');
    }
  }

  Future<void> _acceptChallenge(PrivateMessageItem msg) async {
    final code = msg.inviteRoomCode;
    if (code == null || _joiningRoom) return;
    setState(() => _joiningRoom = true);
    try {
      final result = await MultiplayerService.instance.joinPrivateRoom(code);
      if (!mounted) return;
      if (result.success && result.matchId != null) {
        final hostId = result.opponentId ?? '';
        final hostData =
            await MultiplayerService.instance.fetchOpponentData(hostId);
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OnlineGameScreen(
              matchId: result.matchId!,
              opponentId: hostId,
              seed: result.seed ?? 1000,
              questionIds: result.questionIds ?? [],
              opponentName:
                  (hostData?['display_name'] ?? widget.otherDisplayName)
                      .toString(),
              opponentAvatarIndex:
                  (hostData?['avatar_index'] as num?)?.toInt() ?? 0,
              isBot: false,
            ),
          ),
        );
      } else {
        setState(
          () => _inlineError = result.error ?? 'انتهت مهلة الغرفة أو اكتملت',
        );
      }
    } finally {
      if (mounted) setState(() => _joiningRoom = false);
    }
  }

  Future<void> _acceptGuildInvite(PrivateMessageItem msg) async {
    final gid = msg.inviteGuildId;
    if (gid == null || gid.isEmpty) return;
    final err = await GuildService.instance.joinGuild(gid);
    if (!mounted) return;
    if (err != null) {
      TopNotification.showError(context, err);
    } else {
      TopNotification.showSuccess(
        context,
        'تم انضمامك إلى كتيبة ${msg.inviteGuildName ?? ''} بنجاح 🛡️',
      );
    }
  }

  Future<void> _reportMessage(PrivateMessageItem msg) async {
    final reason = await showChatReportReasonDialog(context);
    if (reason == null || !mounted) return;
    final ok = await _dm.reportMessage(msg.id, reason: reason);
    if (!mounted) return;
    TopNotification.showSuccess(
      context,
      ok
          ? 'تم استلام البلاغ وحفظ سياق المحادثة لمراجعة المالك 🛡️'
          : 'تعذر إرسال البلاغ حالياً',
    );
  }

  Future<void> _blockOtherUser() async {
    final err = await _dm.toggleUserBlock(widget.otherUserId);
    if (!mounted) return;
    if (err != null) {
      TopNotification.showError(context, err);
    } else {
      TopNotification.showSuccess(
        context,
        'تم حظر ${widget.otherDisplayName} بنجاح 🚫',
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final control = AppControlService.instance;
    final enabled = control.isFeatureEnabled('private_chat');
    final dyn = control.releaseConfigNotifier.value.dynamicSettings;
    final meta = _dm.activeThreadMeta;
    final myUid = _dm.currentUserId;
    final canFreeText =
        enabled && meta.canSendFreeText && !meta.isFrozen && !meta.isBlocked;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                PrivateChatHeader(
                  displayName: widget.otherDisplayName,
                  playerCode: widget.otherPlayerCode,
                  canInvite: enabled && !meta.isFrozen && !meta.isBlocked,
                  isSending: _dm.isSending,
                  onBack: () => Navigator.of(context).pop(),
                  onChallengeInvite: _sendChallengeInvite,
                  onGuildInvite: _sendGuildInvite,
                  onBlockUser: _blockOtherUser,
                ),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    '🕌 تلتزم المحادثات بآداب الإسلام • تُحذف تلقائياً بعد ${dyn.dmTtlDays} يوماً وتخضع لرقابة المالك عند البلاغات.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: Colors.white.withValues(alpha: 0.74),
                      fontSize: 11,
                    ),
                  ),
                ),
                if (meta.isFrozen)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      '❄️ تم تجميد هذه المحادثة من الإدارة${meta.frozenReason.isNotEmpty ? ': ${meta.frozenReason}' : ''}',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.amberAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (!enabled)
                  const Expanded(
                    child: Center(
                      child: Text(
                        'المحادثات الخاصة متوقفة مؤقتاً من الإدارة 🔒',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white70,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  )
                else ...[
                  Expanded(
                    child: _dm.isLoadingThread && _dm.activeMessages.isEmpty
                        ? Center(child: CircularProgressIndicator(color: accent))
                        : _dm.activeMessages.isEmpty
                            ? const Center(
                                child: Text(
                                  'ابدأ التحية مع صديقك بعبارة طيبة\nأو ادعه لنزال معرفي مباشر ⚔️',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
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
                                itemCount: _dm.activeMessages.length,
                                itemBuilder: (_, idx) {
                                  final msg = _dm.activeMessages[idx];
                                  final isMine =
                                      myUid != null && msg.senderId == myUid;
                                  return PrivateChatBubble(
                                    message: msg,
                                    isMine: isMine,
                                    onAcceptChallenge: msg.isChallengeInvite
                                        ? () => _acceptChallenge(msg)
                                        : null,
                                    onAcceptGuildInvite: msg.isGuildInvite
                                        ? () => _acceptGuildInvite(msg)
                                        : null,
                                    onReport: !isMine
                                        ? () => _reportMessage(msg)
                                        : null,
                                  );
                                },
                              ),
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
                  if (!meta.isFrozen && !meta.isBlocked)
                    PrivateChatQuickPhrasesStrip(
                      isSending: _dm.isSending,
                      onSelectPhrase: (p) => _sendText(quickPhrase: p),
                    ),
                  PrivateChatComposer(
                    controller: _ctrl,
                    canFreeText: canFreeText,
                    isSending: _dm.isSending,
                    maxChars: dyn.dmMaxChars,
                    onSend: () => _sendText(),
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
