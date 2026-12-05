import '../../../data/services/profile_service.dart';

/// Standardized completion result emitted by all 6 Plan 22 interactive puzzle widgets.
class PuzzleOutcome {
  final bool isCorrect;
  final int hintsUsed;
  final int bonusWordsFound;
  final String? summaryNote;

  const PuzzleOutcome({
    required this.isCorrect,
    this.hintsUsed = 0,
    this.bonusWordsFound = 0,
    this.summaryNote,
  });
}

typedef PuzzleCompletedCallback = void Function(PuzzleOutcome outcome);

/// Optional custom coin-spending hook (e.g. for deterministic tests or Oasis mode).
/// Defaults to deducting from [ProfileService.instance.activeProfile] when omitted.
typedef PuzzleHintPurchaser = Future<bool> Function(int coinCost, String reason);

/// Default coin spender tied directly to the active player's dinars balance.
Future<bool> defaultPuzzleHintPurchaser(int coinCost, String reason) async {
  if (coinCost <= 0) return true;
  final profile = ProfileService.instance.activeProfile;
  if (profile == null) return false;
  if (profile.coins < coinCost) return false;
  profile.coins -= coinCost;
  await ProfileService.instance.saveActiveProfileAndSync();
  return true;
}
