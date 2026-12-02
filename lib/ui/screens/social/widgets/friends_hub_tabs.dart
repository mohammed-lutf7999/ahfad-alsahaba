import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/date_formatters.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/social_chat_models.dart';

export 'friends_requests_tab.dart';

/// Tab 1: Active 1-to-1 private conversations list (RPC-only, 0 Realtime sockets).
class ConversationsTabView extends StatelessWidget {
  final List<PrivateConversationSummary> conversations;
  final Future<void> Function() onRefresh;
  final ValueChanged<PrivateConversationSummary> onOpenThread;

  const ConversationsTabView({
    super.key,
    required this.conversations,
    required this.onRefresh,
    required this.onOpenThread,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: accent,
      child: conversations.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(28),
              children: const [
                SizedBox(height: 36),
                Icon(Icons.forum_outlined, size: 48, color: Colors.white38),
                SizedBox(height: 12),
                Text(
                  'لا توجد محادثات خاصة بعد.\nأضف أصدقاءك بكود الفارس (SAH-XXXX) ثم ابدأ المراسلة!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
              itemCount: conversations.length,
              itemBuilder: (_, i) {
                final c = conversations[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: c.unreadCount > 0
                          ? accent.withValues(alpha: 0.7)
                          : Colors.white12,
                    ),
                  ),
                  child: ListTile(
                    onTap: () => onOpenThread(c),
                    leading: CircleAvatar(
                      backgroundColor: accent.withValues(alpha: 0.2),
                      child: Icon(Icons.person_rounded, color: accent),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.otherDisplayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (c.lastMessageAt != null)
                          Text(
                            DateFormatters.formatHourMinute(c.lastMessageAt!),
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white54,
                              fontSize: 10.5,
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      c.isFrozen
                          ? '❄️ محادثة مجمدة إدارياً'
                          : (c.lastMessagePreview.isNotEmpty
                              ? c.lastMessagePreview
                              : 'اضغط لفتح المحادثة'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    trailing: c.unreadCount > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${c.unreadCount}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: AppTheme.primaryDark,
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Colors.white54,
                          ),
                  ),
                );
              },
            ),
    );
  }
}

/// Tab 2: Accepted mutual friends list with quick Chat & Unfriend actions.
class FriendsListTabView extends StatelessWidget {
  final List<FriendProfileItem> friends;
  final bool canPrivateChat;
  final Future<void> Function() onRefresh;
  final ValueChanged<FriendProfileItem> onOpenChat;
  final ValueChanged<FriendProfileItem> onRemoveFriend;

  const FriendsListTabView({
    super.key,
    required this.friends,
    required this.canPrivateChat,
    required this.onRefresh,
    required this.onOpenChat,
    required this.onRemoveFriend,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: accent,
      child: friends.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(28),
              children: const [
                SizedBox(height: 36),
                Icon(Icons.group_add_rounded, size: 48, color: Colors.white38),
                SizedBox(height: 12),
                Text(
                  'قائمة الأصدقاء فارغة حالياً.\nشارك كود الفارس الخاص بك أو أدخل كود صديقك بالأعلى!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.6,
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
              itemCount: friends.length,
              itemBuilder: (_, i) {
                final f = friends[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: customTheme.surfaceCard.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: accent.withValues(alpha: 0.18),
                        child: Icon(Icons.shield_rounded, color: accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${f.playerCode ?? '—'} • 🏆 ${f.trophies} • Lv.${f.playerLevel}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                color: Colors.white60,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canPrivateChat)
                        IconButton(
                          tooltip: 'مراسلة خاصة 💬',
                          onPressed: () => onOpenChat(f),
                          icon: Icon(Icons.chat_rounded, color: accent),
                        ),
                      IconButton(
                        tooltip: 'إزالة من الأصدقاء',
                        onPressed: () => onRemoveFriend(f),
                        icon: const Icon(
                          Icons.person_remove_rounded,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

