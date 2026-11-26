import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Loads and manages the 3 Impeller-compatible GLSL fragment shaders for the
/// Conquest Map 2.5D tabletop engine with automatic graceful Canvas fallback.
class ConquestShaderController extends ChangeNotifier {
  static const String fogAsset = 'assets/shaders/fog_of_war.frag';
  static const String waterAsset = 'assets/shaders/water_shimmer.frag';
  static const String dayNightAsset = 'assets/shaders/day_night_grade.frag';

  /// Allows deterministic unit/widget tests to exercise the Canvas fallback path.
  @visibleForTesting
  static bool forceFallbackForTesting = false;

  ui.FragmentProgram? _fogProgram;
  ui.FragmentProgram? _waterProgram;
  ui.FragmentProgram? _dayNightProgram;
  bool _loaded = false;
  bool _loadFailed = false;
  bool _disposed = false;

  ui.FragmentProgram? get fogProgram =>
      forceFallbackForTesting ? null : _fogProgram;
  ui.FragmentProgram? get waterProgram =>
      forceFallbackForTesting ? null : _waterProgram;
  ui.FragmentProgram? get dayNightProgram =>
      forceFallbackForTesting ? null : _dayNightProgram;

  bool get isLoaded => _loaded;
  bool get loadFailed => _loadFailed || forceFallbackForTesting;

  bool get hasAnyShader =>
      !forceFallbackForTesting &&
      (_fogProgram != null ||
          _waterProgram != null ||
          _dayNightProgram != null);

  /// Returns `true` only when shaders loaded cleanly AND the user has not
  /// enabled reduced-motion accessibility (`disableAnimations`).
  bool shouldRenderShaders(BuildContext context) {
    if (forceFallbackForTesting) return false;
    if (MediaQuery.disableAnimationsOf(context)) return false;
    return hasAnyShader;
  }

  /// Loads all 3 fragment programs asynchronously without blocking first paint.
  Future<void> loadShaders() async {
    if (_loaded || _disposed) return;
    if (forceFallbackForTesting) {
      _loaded = true;
      _loadFailed = true;
      return;
    }

    try {
      final results = await Future.wait<ui.FragmentProgram?>([
        _safeLoad(fogAsset),
        _safeLoad(waterAsset),
        _safeLoad(dayNightAsset),
      ]);
      if (_disposed) return;
      _fogProgram = results[0];
      _waterProgram = results[1];
      _dayNightProgram = results[2];
      _loadFailed = _fogProgram == null &&
          _waterProgram == null &&
          _dayNightProgram == null;
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('ConquestShaderController fallback activated: $e');
      _loadFailed = true;
      _loaded = true;
      if (!_disposed) notifyListeners();
    }
  }

  Future<ui.FragmentProgram?> _safeLoad(String assetPath) async {
    try {
      return await ui.FragmentProgram.fromAsset(assetPath);
    } catch (e) {
      debugPrint('Shader "$assetPath" unavailable (Canvas fallback): $e');
      return null;
    }
  }

  /// Computes smooth day/night lighting factor (`0.0` = bright desert day,
  /// `1.0` = warm starlit desert night) from local device hour.
  static double computeNightFactor(DateTime localTime) {
    final hour = localTime.hour + (localTime.minute / 60.0);
    if (hour >= 7.0 && hour <= 17.0) return 0.0;
    if (hour >= 20.0 || hour <= 4.5) return 0.85;
    if (hour > 17.0 && hour < 20.0) {
      return ((hour - 17.0) / 3.0) * 0.85;
    }
    // Dawn transition 04:30 -> 07:00
    return (1.0 - ((hour - 4.5) / 2.5)).clamp(0.0, 1.0) * 0.85;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
