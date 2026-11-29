import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../../data/models/conquest/conquest_models.dart';
import '../../../widgets/royal_coin_icon.dart';

/// Compact RTL Micro-Lore bottom sheet displayed when tapping any stage node.
///
/// Shows Hijri date, 2-line Micro-Lore, expandable «اقرأ القصة كاملة 📖»,
/// guaranteed reward preview, and «⚔️ انطلق للمعركة» action CTA.
class ConquestMicroLoreSheet extends StatefulWidget {
  final ConquestStage stage;
  final int earnedStars;
  final bool isUnlocked;
  final bool isComingSoon;
  final bool isChestClaimed;
  final String? lockReason;
  final VoidCallback onStartBattle;

  const ConquestMicroLoreSheet({
    super.key,
    required this.stage,
    required this.earnedStars,
    required this.isUnlocked,
    required this.isComingSoon,
    required this.isChestClaimed,
    this.lockReason,
    required this.onStartBattle,
  });

  @override
  State<ConquestMicroLoreSheet> createState() => _ConquestMicroLoreSheetState();
}

class _ConquestMicroLoreSheetState extends State<ConquestMicroLoreSheet> {
  bool _showFullStory = false;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final stage = widget.stage;
    final canPlay = widget.isUnlocked && !widget.isComingSoon;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: customTheme.deepBackground.withValues(alpha: 1.0),
        surfaceTintColor: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                customTheme.surfaceCard.withValues(alpha: 1.0),
                customTheme.deepBackground.withValues(alpha: 1.0),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: customTheme.sovereignAccent, width: 1.8),
            ),
          ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: customTheme.sovereignAccent.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Flexible(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: stage.isBoss
                                  ? const Color(0xFF991B1B)
                                  : const Color(0xFF14532D),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFFFD700)
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              stage.isBoss
                                  ? '⚔️ معركة فاصلة ${stage.stageNumber}'
                                  : 'المرحلة ${stage.stageNumber}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFFFF8E1),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E3A2F),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '📅 ${stage.hijriDate}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFFDE68A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.earnedStars > 0) ...[
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          3,
                          (i) => Icon(
                            i < widget.earnedStars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 18,
                            color: const Color(0xFFFFD700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  stage.title,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFFF8E1),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: customTheme.readingSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: customTheme.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stage.microLore,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.5,
                          height: 1.55,
                          color: customTheme.readingText,
                        ),
                      ),
                      if (_showFullStory) ...[
                        Divider(color: customTheme.borderSubtle, height: 18),
                        Text(
                          stage.fullStory,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            height: 1.65,
                            color: customTheme.readingText.withValues(alpha: 0.92),
                          ),
                        ),
                      ],
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: const ValueKey('conquest_expand_story_btn'),
                          onPressed: () =>
                              setState(() => _showFullStory = !_showFullStory),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            _showFullStory
                                ? 'إخفاء التفاصيل ▲'
                                : 'اقرأ القصة كاملة 📖',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFDE68A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _rewardChip(
                      '❓ ${stage.expectedQuestionCount} أسئلة',
                      const Color(0xFF14532D),
                    ),
                    if (stage.isBoss)
                      _rewardChip(
                        '🛡️ 3 دروع صمود',
                        const Color(0xFF7F1D1D),
                      ),
                    _rewardChip(
                      widget.earnedStars >= 3
                          ? 'مكتمل 3★ (تدريب حر)'
                          : widget.earnedStars >= 1
                              ? '+30 ديناراً عند بلوغ 3★'
                              : stage.isBoss
                                  ? 'حتى 150 ديناراً'
                                  : 'حتى 100 دينار',
                      const Color(0xFF78350F),
                      leading: const RoyalCoinIcon(size: 14),
                    ),
                    if (stage.hasChest)
                      _rewardChip(
                        widget.isChestClaimed
                            ? '🎁 صندوق مفتوح ✓'
                            : '🎁 صندوق +${stage.chestCoins}',
                        const Color(0xFF92400E),
                      ),
                    if (stage.bossTitleName != null)
                      _rewardChip(
                        '🏅 لقب: ${stage.bossTitleName}',
                        const Color(0xFF4C1D95),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    key: const ValueKey('conquest_start_battle_btn'),
                    onPressed: canPlay ? widget.onStartBattle : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: customTheme.sovereignAccent,
                      disabledBackgroundColor: const Color(0xFF334155),
                      foregroundColor: customTheme.onAccent,
                      disabledForegroundColor: const Color(0xFFCBD5E1),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      canPlay
                          ? '⚔️ انطلق للمعركة'
                          : (widget.lockReason ??
                              (widget.isComingSoon
                                  ? 'قريباً ⏳ — المرحلة قيد التجهيز'
                                  : '🔒 أكمل المرحلة السابقة أولاً')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _rewardChip(String label, Color bg, {Widget? leading}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFFFF8E1),
            ),
          ),
        ],
      ),
    );
  }
}
