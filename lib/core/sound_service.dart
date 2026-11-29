import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../data/local/shared_prefs_service.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  // Sound file paths
  // Correct Answer (Randomized)
  static const List<String> _correctSounds = [
    'audio/correct_1.mp3',
    'audio/correct_2.mp3',
    'audio/correct_3.mp3',
  ];

  // Core Gameplay
  static const String wrongSound = 'audio/wrong.mp3';
  static const String levelCompleteSound = 'audio/level_complete.mp3';
  static const String timerTickSound = 'audio/timer_tick.wav';
  static const String hintUseSound = 'audio/hint_use.mp3';
  static const String streakFireSound = 'audio/streak_fire.mp3';

  // UI Sounds
  static const String clickSound = 'audio/click.mp3';
  static const String uiTapSound = 'audio/ui_tap.mp3';
  static const String uiBackSound = 'audio/ui_back.mp3';
  static const String uiAlertSound = 'audio/ui_alert.mp3';

  // Multiplayer & Results
  static const String playerJoinSound = 'audio/player_join.mp3';
  static const String gameStartSound = 'audio/game_start_whistle.mp3';
  static const String victorySound = 'audio/victory_fanfare.mp3';
  static const String defeatSound = 'audio/defeat_soft.mp3';
  static const String rankUpSound = 'audio/rank_up.mp3';

  // Conquest Campaign Natural SFX (100% Music-Free)
  static const String chestOpenSound = 'audio/chest_open.mp3';
  static const String shieldBreakSound = 'audio/shield_break.mp3';
  static const String papyrusFlipSound = 'audio/papyrus_flip.mp3';
  static const String chapterUnlockSound = 'audio/chapter_unlock.mp3';

  /// Complete registry of every bundled audio asset referenced by [SoundService].
  static const List<String> allSoundAssets = [
    'audio/correct_1.mp3',
    'audio/correct_2.mp3',
    'audio/correct_3.mp3',
    wrongSound,
    levelCompleteSound,
    timerTickSound,
    hintUseSound,
    streakFireSound,
    clickSound,
    uiTapSound,
    uiBackSound,
    uiAlertSound,
    playerJoinSound,
    gameStartSound,
    victorySound,
    defeatSound,
    rankUpSound,
    chestOpenSound,
    shieldBreakSound,
    papyrusFlipSound,
    chapterUnlockSound,
  ];

  // Random number generator
  final _random = Random();

  // Reusable audio player pool to eliminate per-click native player creation/disposal churn
  static const int _poolSize = 4;
  final List<AudioPlayer> _sfxPool = [];
  int _sfxPoolIndex = 0;

  // Dedicated player for long celebration fanfares so button clicks never cut them off
  AudioPlayer? _celebrationPlayer;
  int _celebrationPlaySeq = 0;
  String? _lastCelebrationAsset;
  DateTime? _lastCelebrationTime;

  // Special player for looping sounds (like timer)
  AudioPlayer? _loopPlayer;

  /// Observable counter for verifying rank-up audio triggers in tests when sound is enabled.
  @visibleForTesting
  int rankUpPlayCount = 0;

  @visibleForTesting
  int defeatPlayCount = 0;

  bool _isCelebrationAsset(String assetPath) {
    return assetPath == levelCompleteSound ||
        assetPath == rankUpSound ||
        assetPath == victorySound ||
        assetPath == defeatSound ||
        assetPath == chapterUnlockSound;
  }

  AudioPlayer _nextSfxPlayer() {
    if (_sfxPool.length < _poolSize) {
      final player = AudioPlayer();
      _sfxPool.add(player);
      return player;
    }
    final player = _sfxPool[_sfxPoolIndex];
    _sfxPoolIndex = (_sfxPoolIndex + 1) % _poolSize;
    return player;
  }

  Future<void> playSound(String assetPath, {double volume = 1.0}) async {
    if (!SharedPrefsService.getSoundEnabled()) return;

    try {
      final isCelebration = _isCelebrationAsset(assetPath);
      int? celebrationSeq;
      final AudioPlayer player;
      if (isCelebration) {
        final now = DateTime.now();
        if (_lastCelebrationAsset == assetPath &&
            _lastCelebrationTime != null &&
            now.difference(_lastCelebrationTime!).inMilliseconds < 150) {
          return;
        }
        _lastCelebrationAsset = assetPath;
        _lastCelebrationTime = now;
        celebrationSeq = ++_celebrationPlaySeq;
        _celebrationPlayer ??= AudioPlayer();
        player = _celebrationPlayer!;
      } else {
        player = _nextSfxPlayer();
      }

      await player.stop();
      if (celebrationSeq != null && celebrationSeq != _celebrationPlaySeq) {
        return;
      }
      await player.setVolume(volume);
      if (celebrationSeq != null && celebrationSeq != _celebrationPlaySeq) {
        return;
      }
      await player.play(AssetSource(assetPath));
    } catch (e) {
      debugPrint('Error playing sound ($assetPath): $e');
    }
  }

  // --- Gameplay Methods ---
  Future<void> playCorrect() async {
    final randomSound = _correctSounds[_random.nextInt(_correctSounds.length)];
    await playSound(randomSound);
  }

  Future<void> playWrong() async => playSound(wrongSound);
  Future<void> playLevelComplete() async => playSound(levelCompleteSound);

  // Hint & Streak
  Future<void> playHintUse() async => playSound(hintUseSound);
  Future<void> playStreak() async => playSound(streakFireSound);

  // --- Timer Methods ---
  Future<void> startTimerTick() async {
    if (!SharedPrefsService.getSoundEnabled()) return;
    try {
      _loopPlayer ??= AudioPlayer();
      await _loopPlayer!.stop();
      await _loopPlayer!.setVolume(0.5);
      await _loopPlayer!.setReleaseMode(ReleaseMode.loop);
      await _loopPlayer!.play(AssetSource(timerTickSound));
    } catch (e) {
      debugPrint('Error starting timer sound: $e');
    }
  }

  Future<void> stopTimerTick() async {
    try {
      await _loopPlayer?.stop();
    } catch (e) {
      debugPrint('Error stopping timer sound: $e');
    }
  }

  // --- UI Methods ---
  Future<void> playClick() async => playSound(clickSound);
  Future<void> playTap() async => playSound(uiTapSound);
  Future<void> playBack() async => playSound(uiBackSound);
  Future<void> playAlert() async => playSound(uiAlertSound);

  // --- Conquest Campaign Methods ---
  Future<void> playChestOpen() async => playSound(chestOpenSound);
  Future<void> playShieldBreak() async => playSound(shieldBreakSound);
  Future<void> playPapyrusFlip() async => playSound(papyrusFlipSound);
  Future<void> playChapterUnlock() async => playSound(chapterUnlockSound);

  // --- Multiplayer & Results Methods ---
  Future<void> playPlayerJoin() async => playSound(playerJoinSound);
  Future<void> playGameStart() async => playSound(gameStartSound);
  Future<void> playVersusImpact() async => playSound(gameStartSound);
  Future<void> playVictory() async => playSound(victorySound);
  Future<void> playDefeat() async {
    if (!SharedPrefsService.getSoundEnabled()) return;
    defeatPlayCount++;
    await playSound(defeatSound);
  }

  /// Plays the solemn human vocal rank-up fanfare (`assets/audio/rank_up.mp3`)
  /// safely respecting mute settings and catching any platform audio errors.
  Future<void> playRankUp() async {
    if (!SharedPrefsService.getSoundEnabled()) return;
    rankUpPlayCount++;
    try {
      await playSound(rankUpSound);
    } catch (e) {
      debugPrint('Error in playRankUp: $e');
    }
  }

  Future<void> playNotification() async => playSound(uiAlertSound);
}
