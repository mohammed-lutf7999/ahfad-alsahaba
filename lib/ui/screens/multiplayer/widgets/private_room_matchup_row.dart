import 'package:flutter/material.dart';

import '../../../../core/theme/app_custom_theme.dart';
import '../../../widgets/animated_avatar_frame.dart';
import '../../../widgets/avatar_selector.dart';

/// Host vs Guest matchup visualizer row for [PrivateRoomLobbyScreen].
class PrivateRoomMatchupRow extends StatelessWidget {
  const PrivateRoomMatchupRow({
    super.key,
    required this.hostName,
    required this.hostAvatarIndex,
    required this.hostFrameKey,
    required this.guestJoined,
    required this.guestData,
    required this.startCountdown,
    required this.pulseAnimation,
  });

  final String hostName;
  final int hostAvatarIndex;
  final String hostFrameKey;
  final bool guestJoined;
  final Map<String, dynamic>? guestData;
  final int startCountdown;
  final Animation<double> pulseAnimation;

  @override
  Widget build(BuildContext context) {
    final customTheme = AppCustomTheme.of(context);
    final accent = customTheme.sovereignAccent;
    return Row(
      children: [
        Expanded(
          child: _buildPlayerSlot(
            customTheme: customTheme,
            name: hostName,
            avatarIndex: hostAvatarIndex,
            frameKey: hostFrameKey,
            borderColor: const Color(0xFF4ADE80).withValues(alpha: 0.45),
            badgeText: '👑 المضيف (جاهز)',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: guestJoined
              ? Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent,
                  ),
                  child: Center(
                    child: Text(
                      '$startCountdown',
                      style: TextStyle(
                        color: customTheme.onAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                )
              : Text(
                  'VS',
                  style: TextStyle(
                    color: accent.withValues(alpha: 0.85),
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
        ),
        Expanded(
          child: guestJoined
              ? _buildPlayerSlot(
                  customTheme: customTheme,
                  name: guestData?['display_name'] ??
                      guestData?['name'] ??
                      'الفارس الضيف',
                  avatarIndex:
                      (guestData?['avatar_index'] as num?)?.toInt() ?? 0,
                  frameKey: guestData?['equipped_frame'] ?? 'frame_bronze',
                  borderColor: accent.withValues(alpha: 0.65),
                  badgeText: '⚔️ انضم للنزال!',
                )
              : _buildWaitingSlot(customTheme),
        ),
      ],
    );
  }

  Widget _buildPlayerSlot({
    required AppCustomTheme customTheme,
    required String name,
    required int avatarIndex,
    required String frameKey,
    required Color borderColor,
    required String badgeText,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: customTheme.surfaceCard.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          AnimatedAvatarFrame(
            size: 56,
            frameKey: frameKey,
            child: ProfileAvatar(avatarIndex: avatarIndex, size: 46),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: TextStyle(
              color: customTheme.textLight,
              fontWeight: FontWeight.bold,
              fontSize: 14,
              fontFamily: 'Cairo',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badgeText,
              style: const TextStyle(
                color: Color(0xFF4ADE80),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingSlot(AppCustomTheme customTheme) {
    final accent = customTheme.sovereignAccent;
    return ScaleTransition(
      scale: pulseAnimation,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: customTheme.surfaceCard.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accent.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'بانتظار الصديق..',
              style: TextStyle(
                color: customTheme.textMuted,
                fontSize: 13,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'شارك الكود معه',
              style: TextStyle(
                color: customTheme.textMuted.withValues(alpha: 0.65),
                fontSize: 11,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
