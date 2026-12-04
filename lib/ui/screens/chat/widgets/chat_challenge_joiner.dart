import 'package:flutter/material.dart';

import '../../../../data/services/multiplayer_service.dart';
import '../../multiplayer/online_game_screen.dart';

/// Shared helper to join a private challenge room from Diwan, Guild Chat, or Private Chat.
/// Returns `null` on successful navigation or a user-facing Arabic error message otherwise.
Future<String?> joinChatChallengeRoom(
  BuildContext context, {
  required String roomCode,
  required String fallbackOpponentName,
  int fallbackAvatarIndex = 0,
  bool popCurrentBeforePush = false,
}) async {
  final result = await MultiplayerService.instance.joinPrivateRoom(roomCode);
  if (!context.mounted) return null;
  if (!result.success || result.matchId == null) {
    return result.error ?? 'انتهت مهلة الغرفة أو اكتمل عددها';
  }

  final hostId = result.opponentId ?? '';
  final hostData = await MultiplayerService.instance.fetchOpponentData(hostId);
  if (!context.mounted) return null;

  final navigator = Navigator.of(context);
  if (popCurrentBeforePush) {
    navigator.pop();
  }
  await navigator.push(
    MaterialPageRoute(
      builder: (_) => OnlineGameScreen(
        matchId: result.matchId!,
        opponentId: hostId,
        seed: result.seed ?? 1000,
        questionIds: result.questionIds ?? [],
        opponentName:
            (hostData?['display_name'] ?? fallbackOpponentName).toString(),
        opponentAvatarIndex:
            (hostData?['avatar_index'] as num?)?.toInt() ?? fallbackAvatarIndex,
        isBot: false,
        isPrivate: true,
      ),
    ),
  );
  return null;
}
