import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/chat_message_model.dart';

/// Header, quick-phrases strip, and composer bar for [PrivateChatScreen].
class PrivateChatHeader extends StatelessWidget {
  final String displayName;
  final String? playerCode;
  final bool canInvite;
  final bool isSending;
  final VoidCallback onBack;
  final VoidCallback onChallengeInvite;
  final VoidCallback onGuildInvite;
  final VoidCallback onBlockUser;

  const PrivateChatHeader({
    super.key,
    required this.displayName,
    this.playerCode,
    required this.canInvite,
    required this.isSending,
    required this.onBack,
    required this.onChallengeInvite,
    required this.onGuildInvite,
    required this.onBlockUser,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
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
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: accent,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (playerCode != null)
                  Text(
                    playerCode!,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      color: Colors.white60,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          if (canInvite) ...[
            IconButton(
              tooltip: 'دعوة نزال خاص ⚔️',
              onPressed: isSending ? null : onChallengeInvite,
              icon: Icon(Icons.sports_kabaddi_rounded, color: accent),
            ),
            IconButton(
              tooltip: 'دعوة للكتيبة 🛡️',
              onPressed: isSending ? null : onGuildInvite,
              icon: const Icon(Icons.shield_rounded, color: Color(0xFF10B981)),
            ),
          ],
          PopupMenuButton<String>(
            color: AppTheme.primaryDark,
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white70),
            onSelected: (v) {
              if (v == 'block') onBlockUser();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'block',
                child: Text(
                  'حظر هذا المستخدم 🚫',
                  style: TextStyle(fontFamily: 'Cairo', color: Colors.redAccent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PrivateChatQuickPhrasesStrip extends StatelessWidget {
  final bool isSending;
  final ValueChanged<String> onSelectPhrase;

  const PrivateChatQuickPhrasesStrip({
    super.key,
    required this.isSending,
    required this.onSelectPhrase,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppCustomTheme.of(context).sovereignAccent;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: QuickChivalricPhrases.all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final phrase = QuickChivalricPhrases.all[i];
          return ActionChip(
            backgroundColor: accent.withValues(alpha: 0.14),
            side: BorderSide(color: accent.withValues(alpha: 0.4)),
            label: Text(
              phrase,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 11.5,
              ),
            ),
            onPressed: isSending ? null : () => onSelectPhrase(phrase),
          );
        },
      ),
    );
  }
}

class PrivateChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final bool canFreeText;
  final bool isSending;
  final int maxChars;
  final VoidCallback onSend;

  const PrivateChatComposer({
    super.key,
    required this.controller,
    required this.canFreeText,
    required this.isSending,
    required this.maxChars,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    if (!canFreeText) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: customTheme.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: const Text(
          'الكتابة الحرة مقيدة حالياً — يمكنك استخدام العبارات الجاهزة أو الدعوات بالأعلى.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              maxLength: maxChars,
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 13.5,
              ),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'اكتب رسالة محترمة لصديقك...',
                hintStyle: const TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white54,
                  fontSize: 13,
                ),
                filled: true,
                fillColor: customTheme.surfaceCard,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.35)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.3)),
                ),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 46,
            width: 46,
            child: ElevatedButton(
              onPressed: isSending ? null : onSend,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: AppTheme.primaryDark,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
