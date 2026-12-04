import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_theme.dart';
import '../../../core/haptic_service.dart';
import '../../../core/invite_code_normalizer.dart';
import '../../../core/sound_service.dart';
import '../../../core/theme/app_custom_theme.dart';
import '../../../data/services/app_control_service.dart';
import '../../../data/services/friends_and_dm_service.dart';
import '../../../data/services/profile_service.dart';
import '../../widgets/top_notification.dart';
import 'private_chat_screen.dart';
import 'widgets/friends_hub_tabs.dart';

/// Unified Friendships & Mutual 1-to-1 Private Chats Hub (v1.4.0).
/// Uses O(1) RPCs strictly with ZERO Realtime WebSocket connections.
class FriendsHubScreen extends StatefulWidget {
  const FriendsHubScreen({super.key});

  @override
  State<FriendsHubScreen> createState() => _FriendsHubScreenState();
}

class _FriendsHubScreenState extends State<FriendsHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final FriendsAndDmService _dm = FriendsAndDmService.instance;
  final TextEditingController _codeCtrl = TextEditingController();
  bool _sendingReq = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _dm.addListener(_onChanged);
    AppControlService.instance.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dm.loadFriendsAndConversations();
    });
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dm.removeListener(_onChanged);
    AppControlService.instance.removeListener(_onChanged);
    _codeCtrl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _sendByCode() async {
    final code = InviteCodeNormalizer.normalizePlayerCode(_codeCtrl.text);
    if (code.length < 4 || _sendingReq) return;
    if (_codeCtrl.text != code) _codeCtrl.text = code;
    unawaited(HapticService.instance.tap());
    setState(() => _sendingReq = true);
    try {
      final err = await _dm.sendFriendRequest(playerCode: code);
      if (!mounted) return;
      if (err != null) {
        TopNotification.showError(context, err);
      } else {
        unawaited(SoundService().playClick());
        _codeCtrl.clear();
        TopNotification.showSuccess(context, 'تم إرسال طلب الصداقة بنجاح 🤝');
      }
    } finally {
      if (mounted) setState(() => _sendingReq = false);
    }
  }

  Future<void> _openPrivateChat({
    required String userId,
    required String displayName,
    String? playerCode,
  }) async {
    unawaited(SoundService().playClick());
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrivateChatScreen(
          otherUserId: userId,
          otherDisplayName: displayName,
          otherPlayerCode: playerCode,
        ),
      ),
    );
    if (mounted) {
      unawaited(_dm.loadFriendsAndConversations());
    }
  }

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final control = AppControlService.instance;
    final friendshipsOn = control.isFeatureEnabled('friendships');
    final privateChatOn = control.isFeatureEnabled('private_chat');
    final anyEnabled = friendshipsOn || privateChatOn;
    final myCode = ProfileService.instance.activeProfile?.playerCode ?? '';
    final incomingCount = _dm.hub.incomingRequests.length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: customTheme.backgroundGradient),
          child: SafeArea(
            child: Column(
              children: [
                _buildHeader(accent, myCode),
                if (!anyEnabled)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'نظام الأصدقاء والمحادثات الخاصة متوقف مؤقتاً من الإدارة 🔒',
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
                else if (!_dm.isAuthenticated)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'سجّل الدخول بحساب Google لإضافة الأصدقاء والمراسلة الخاصة بأمان 🛡️',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.white70,
                            fontSize: 14.5,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ),
                  )
                else ...[
                  if (friendshipsOn) _buildAddFriendBar(customTheme, accent),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: customTheme.surfaceCard.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.32),
                        ),
                      ),
                      child: TabBar(
                        controller: _tabs,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        labelColor: customTheme.onAccent,
                        unselectedLabelColor: Colors.white70,
                        dividerColor: Colors.transparent,
                        labelStyle: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                        tabs: [
                          const Tab(text: '💬 المحادثات'),
                          Tab(text: '👥 الأصدقاء (${_dm.hub.friends.length})'),
                          Tab(
                            text: incomingCount > 0
                                ? '📩 الطلبات ($incomingCount)'
                                : '📩 الطلبات',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: _dm.isLoadingHub &&
                            _dm.conversations.isEmpty &&
                            _dm.hub.friends.isEmpty
                        ? Center(child: CircularProgressIndicator(color: accent))
                        : TabBarView(
                            controller: _tabs,
                            children: [
                              ConversationsTabView(
                                conversations: _dm.conversations,
                                onRefresh: _dm.loadFriendsAndConversations,
                                onOpenThread: (c) => _openPrivateChat(
                                  userId: c.otherUserId,
                                  displayName: c.otherDisplayName,
                                  playerCode: c.otherPlayerCode,
                                ),
                              ),
                              FriendsListTabView(
                                friends: _dm.hub.friends,
                                canPrivateChat: privateChatOn,
                                onRefresh: _dm.loadFriendsAndConversations,
                                onOpenChat: (f) => _openPrivateChat(
                                  userId: f.userId,
                                  displayName: f.displayName,
                                  playerCode: f.playerCode,
                                ),
                                onRemoveFriend: (f) async {
                                  final err = await _dm.respondFriendRequest(
                                    f.friendshipId,
                                    'unfriend',
                                  );
                                  if (!context.mounted) return;
                                  if (err != null) {
                                    TopNotification.showError(context, err);
                                  } else {
                                    TopNotification.showSuccess(
                                      context,
                                      'تمت إزالة ${f.displayName} من الأصدقاء',
                                    );
                                  }
                                },
                              ),
                              RequestsAndBlocksTabView(
                                hub: _dm.hub,
                                onRefresh: _dm.loadFriendsAndConversations,
                                onRespond: (fid, action) async {
                                  final err =
                                      await _dm.respondFriendRequest(fid, action);
                                  if (!context.mounted) return;
                                  if (err != null) {
                                    TopNotification.showError(context, err);
                                  }
                                },
                                onUnblock: (uid) async {
                                  final err = await _dm.toggleUserBlock(uid);
                                  if (!context.mounted) return;
                                  if (err != null) {
                                    TopNotification.showError(context, err);
                                  }
                                },
                              ),
                            ],
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Color accent, String myCode) {
    return Padding(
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
            child: Text(
              'الأصدقاء والمحادثات الخاصة 👥',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                color: accent,
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (myCode.isNotEmpty)
            InkWell(
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: myCode));
                if (!mounted) return;
                TopNotification.showSuccess(
                  context,
                  'تم نسخ كودك: $myCode 📋',
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  '$myCode 📋',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAddFriendBar(AppCustomTheme customTheme, Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _codeCtrl,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 13.5,
              ),
              decoration: InputDecoration(
                hintText: 'أضف صديقاً بكود الفارس (مثال: SAH-A1B2)...',
                hintStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white54,
                  fontSize: 12.5,
                ),
                filled: true,
                fillColor: customTheme.surfaceCard,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.3)),
                ),
              ),
              onSubmitted: (_) => _sendByCode(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 46,
            child: ElevatedButton(
              key: const Key('btn_add_friend_by_code'),
              onPressed: _sendingReq ? null : _sendByCode,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: AppTheme.primaryDark,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'إضافة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
