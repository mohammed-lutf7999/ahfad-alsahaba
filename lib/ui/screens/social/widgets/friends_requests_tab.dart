import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/social_chat_models.dart';

/// Tab 3: Incoming/outgoing friend requests and blocked users list.
class RequestsAndBlocksTabView extends StatelessWidget {
  final FriendsHubSnapshot hub;
  final Future<void> Function() onRefresh;
  final void Function(String friendshipId, String action) onRespond;
  final ValueChanged<String> onUnblock;

  const RequestsAndBlocksTabView({
    super.key,
    required this.hub,
    required this.onRefresh,
    required this.onRespond,
    required this.onUnblock,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
        children: [
          Text(
            '📩 طلبات صداقة واردة (${hub.incomingRequests.length})',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 8),
          if (hub.incomingRequests.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'لا توجد طلبات واردة حالياً.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white60,
                  fontSize: 12.5,
                ),
              ),
            )
          else
            for (final req in hub.incomingRequests)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: customTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${req.playerCode ?? '—'} • 🏆 ${req.trophies}',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white60,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => onRespond(req.friendshipId, 'accept'),
                      child: const Text(
                        'قبول ✅',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onRespond(req.friendshipId, 'decline'),
                      child: const Text(
                        'رفض',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          Text(
            '📤 طلبات مرسلة (${hub.outgoingRequests.length})',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 8),
          if (hub.outgoingRequests.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'لا توجد طلبات مرسلة معلّقة.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white60,
                  fontSize: 12.5,
                ),
              ),
            )
          else
            for (final req in hub.outgoingRequests)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: customTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${req.displayName} (${req.playerCode ?? '—'})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onRespond(req.friendshipId, 'cancel'),
                      child: const Text(
                        'إلغاء الطلب',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.amberAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (hub.blockedUsers.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '🚫 المحظورون (${hub.blockedUsers.length})',
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.redAccent,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 8),
            for (final b in hub.blockedUsers)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: customTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.redAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${b.displayName} (${b.playerCode ?? '—'})',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onUnblock(b.userId),
                      child: const Text(
                        'فك الحظر',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.amberAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
