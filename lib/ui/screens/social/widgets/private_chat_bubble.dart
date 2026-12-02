import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/date_formatters.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/social_chat_models.dart';

/// Displays a single 1-to-1 private chat bubble (text, quick phrase,
/// challenge room invite card, or guild invite card).
class PrivateChatBubble extends StatelessWidget {
  final PrivateMessageItem message;
  final bool isMine;
  final VoidCallback? onAcceptChallenge;
  final VoidCallback? onAcceptGuildInvite;
  final VoidCallback? onReport;

  const PrivateChatBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.onAcceptChallenge,
    this.onAcceptGuildInvite,
    this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    final isInvite = message.isChallengeInvite || message.isGuildInvite;
    final bgColor = isInvite
        ? accent.withValues(alpha: 0.16)
        : (isMine
            ? accent.withValues(alpha: 0.22)
            : customTheme.surfaceCard.withValues(alpha: 0.92));

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.80,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMine ? 16 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 16),
            ),
            border: Border.all(
              color: isInvite
                  ? accent.withValues(alpha: 0.72)
                  : (isMine
                      ? accent.withValues(alpha: 0.45)
                      : Colors.white.withValues(alpha: 0.14)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.messageKind == 'quick_phrase')
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: accent,
                      size: 13,
                    ),
                  if (message.messageKind == 'quick_phrase')
                    const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      message.content,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Colors.white,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
              if (message.isChallengeInvite &&
                  !isMine &&
                  onAcceptChallenge != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: onAcceptChallenge,
                    icon: const Icon(Icons.sports_kabaddi_rounded, size: 17),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'قبول التحدي (${message.inviteRoomCode})',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: AppTheme.primaryDark,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
              if (message.isGuildInvite &&
                  !isMine &&
                  onAcceptGuildInvite != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: onAcceptGuildInvite,
                    icon: const Icon(Icons.shield_rounded, size: 17),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'انضمام لكتيبة ${message.inviteGuildName ?? ''}',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!isMine && onReport != null)
                    InkWell(
                      onTap: onReport,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          'إبلاغ',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.amberAccent.withValues(alpha: 0.78),
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                    ),
                  Text(
                    DateFormatters.formatHourMinute(message.createdAt),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: Colors.white.withValues(alpha: 0.52),
                      fontSize: 10,
                    ),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.isRead
                          ? Icons.done_all_rounded
                          : Icons.done_rounded,
                      size: 13,
                      color: message.isRead ? accent : Colors.white54,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
