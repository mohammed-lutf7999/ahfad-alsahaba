import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/local/shared_prefs_service.dart';

/// Native-backed tactile haptic engine («محرك النبض الحسي الأصلي») with zero
/// external package dependencies.
///
/// Dispatches amplitude-controlled waveforms on Android via [MethodChannel]
/// (`VibratorManager` on API 31+ / `Vibrator + VibrationEffect` on API 26..30),
/// with automatic graceful fallback to Flutter's [HapticFeedback] on iOS or
/// when the native channel is unavailable. Strictly honors
/// [SharedPrefsService.getVibrationEnabled] with zero haptic calls when off.
class HapticService {
  static final HapticService instance = HapticService._internal();
  factory HapticService() => instance;
  HapticService._internal();

  static const String channelName = 'com.ahfad.alsahaba.battle/haptics';
  static const MethodChannel _channel = MethodChannel(channelName);

  /// Observable testing telemetry (strictly zero when vibration is disabled).
  @visibleForTesting
  int dispatchedCount = 0;

  @visibleForTesting
  final List<String> dispatchedPatterns = <String>[];

  @visibleForTesting
  Future<bool?> Function(String method, Map<String, dynamic>? args)?
      nativeInvokerOverride;

  @visibleForTesting
  Future<void> Function(String pattern)? fallbackInvokerOverride;

  @visibleForTesting
  void resetForTesting() {
    dispatchedCount = 0;
    dispatchedPatterns.clear();
    nativeInvokerOverride = null;
    fallbackInvokerOverride = null;
  }

  /// Crisp light touch for navigation tabs, map pins, and secondary actions.
  Future<void> tap() => _dispatch(
        pattern: 'tap',
        timings: const [14],
        amplitudes: const [75],
        fallback: HapticFeedback.selectionClick,
      );

  /// Uplifting crisp double-tick for correct answers.
  Future<void> correct() => _dispatch(
        pattern: 'correct',
        timings: const [0, 18, 45, 28],
        amplitudes: const [0, 120, 0, 185],
        fallback: HapticFeedback.lightImpact,
      );

  /// Firm low double-buzz for wrong answers.
  Future<void> wrong() => _dispatch(
        pattern: 'wrong',
        timings: const [0, 42, 55, 75],
        amplitudes: const [0, 175, 0, 220],
        fallback: HapticFeedback.heavyImpact,
      );

  /// Dramatic shattering impact burst for Boss shield cracks & VS clash.
  Future<void> shieldBreak() => _dispatch(
        pattern: 'shieldBreak',
        timings: const [0, 55, 35, 30, 30, 80],
        amplitudes: const [0, 255, 0, 190, 0, 240],
        fallback: HapticFeedback.heavyImpact,
      );

  /// Tense lub-dub pulse for the final 3 seconds of a question countdown.
  Future<void> heartbeat() => _dispatch(
        pattern: 'heartbeat',
        timings: const [0, 26, 75, 18],
        amplitudes: const [0, 145, 0, 95],
        fallback: HapticFeedback.lightImpact,
      );

  /// Latch click + cascading dinar shimmer for treasure chests & store buys.
  Future<void> chestOpen() => _dispatch(
        pattern: 'chestOpen',
        timings: const [0, 22, 45, 16, 35, 16, 35, 42],
        amplitudes: const [0, 165, 0, 115, 0, 135, 0, 215],
        fallback: HapticFeedback.mediumImpact,
      );

  /// Majestic rising triple-pulse for victories, level-ups, and achievements.
  Future<void> victoryPulse() => _dispatch(
        pattern: 'victoryPulse',
        timings: const [0, 30, 65, 45, 75, 95],
        amplitudes: const [0, 150, 0, 200, 0, 255],
        fallback: HapticFeedback.heavyImpact,
      );

  /// Soft descending double-pulse for defeats or stage retry prompts.
  Future<void> defeatPulse() => _dispatch(
        pattern: 'defeatPulse',
        timings: const [0, 60, 80, 35],
        amplitudes: const [0, 120, 0, 70],
        fallback: HapticFeedback.mediumImpact,
      );

  /// Cancels any active native vibration safely.
  Future<void> cancel() async {
    try {
      if (nativeInvokerOverride != null) {
        await nativeInvokerOverride!('cancel', null);
        return;
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _channel.invokeMethod<bool>('cancel');
      }
    } catch (e) {
      debugPrint('HapticService cancel skipped: $e');
    }
  }

  Future<void> _dispatch({
    required String pattern,
    required List<int> timings,
    required List<int> amplitudes,
    required Future<void> Function() fallback,
  }) async {
    if (!SharedPrefsService.getVibrationEnabled()) return;

    dispatchedCount++;
    dispatchedPatterns.add(pattern);

    final args = <String, dynamic>{
      'timings': timings,
      'amplitudes': amplitudes,
    };

    try {
      bool? handled;
      if (nativeInvokerOverride != null) {
        handled = await nativeInvokerOverride!('vibrate', args);
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        handled = await _channel.invokeMethod<bool>('vibrate', args);
      }
      if (handled == true) return;
    } catch (e) {
      debugPrint('HapticService native channel fallback ($pattern): $e');
    }

    try {
      if (fallbackInvokerOverride != null) {
        await fallbackInvokerOverride!(pattern);
      } else {
        await fallback();
      }
    } catch (e) {
      debugPrint('HapticService fallback error ($pattern): $e');
    }
  }
}
