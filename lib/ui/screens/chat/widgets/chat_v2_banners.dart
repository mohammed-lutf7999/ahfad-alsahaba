import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/chat_message_model.dart';

/// Compact pinned notice banner shown at the top of Diwan chat.
class ChatPinnedNoticeBanner extends StatelessWidget {
  final String notice;
  const ChatPinnedNoticeBanner({super.key, required this.notice});

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.push_pin_rounded, color: accent, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              notice,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Active reply preview bar above the chat composer.
class ChatReplyPreviewBar extends StatelessWidget {
  final ChatMessageModel replyingTo;
  final VoidCallback onCancel;

  const ChatReplyPreviewBar({
    super.key,
    required this.replyingTo,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.reply_rounded, color: accent, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'رد على ${replyingTo.displayName}: ${replyingTo.content}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white70,
                fontSize: 11.5,
              ),
            ),
          ),
          InkWell(
            onTap: onCancel,
            child: const Icon(
              Icons.close_rounded,
              color: Colors.white54,
              size: 16,
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline validation/error feedback strip for chat sheets.
class ChatInlineFeedbackBar extends StatelessWidget {
  final String message;
  const ChatInlineFeedbackBar({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
        ),
        child: Text(
          message,
          style: const TextStyle(
            fontFamily: 'Cairo',
            color: Colors.amberAccent,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
