import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:in_app_update/in_app_update.dart';

import '../local/shared_prefs_service.dart';
import '../models/control/app_release_config_model.dart';

/// Result of probing Google Play Core `InAppUpdate.checkForUpdate()`.
class PlayStoreUpdateProbe {
  /// `true` when Google Play Core responded authoritatively on an Android device.
  /// `false` on web/iOS, sideloaded APKs, offline devices, or unit tests.
  final bool sourceKnown;
  final bool updateAvailable;
  final int? availableVersionCode;

  const PlayStoreUpdateProbe({
    required this.sourceKnown,
    required this.updateAvailable,
    this.availableVersionCode,
  });

  const PlayStoreUpdateProbe.unavailable()
      : sourceKnown = false,
        updateAvailable = false,
        availableVersionCode = null;
}

/// Resolution produced by [DynamicInAppUpdateService.resolveOptionalUpdate].
class OptionalUpdateDecision {
  final bool shouldPrompt;
  final AppReleaseConfig effectiveConfig;
  final bool discoveredViaPlayCore;
  final bool suppressedPrematureRemote;

  const OptionalUpdateDecision({
    required this.shouldPrompt,
    required this.effectiveConfig,
    this.discoveredViaPlayCore = false,
    this.suppressedPrematureRemote = false,
  });
}

typedef PlayStoreProbeCallback = Future<PlayStoreUpdateProbe> Function();

/// Dual-intelligence automatic optional update service (Plan 22 / M39).
///
/// Eliminates manual `latest_version_code` sync friction after Play Store
/// approvals while preventing premature prompts while a release is still in review:
/// 1. Probes Google Play Core (`InAppUpdate.checkForUpdate()`) with a 6-hour
///    cooldown cache so it never slows startup or spams Play Services.
/// 2. If Play Core reports `updateAvailable` (`availableVersionCode > currentBuild`),
///    auto-triggers the royal optional update prompt even if `latest_version_code`
///    in `app_release_config` was not bumped yet!
/// 3. If Play Core authoritatively reports `updateNotAvailable`, suppresses a
///    premature optional prompt even if an admin bumped `latest_version_code` early.
/// 4. If Play Core is unavailable (offline / sideloaded / non-Android / tests),
///    gracefully falls back to `app_release_config.isOptionalUpdateAvailable`.
class DynamicInAppUpdateService {
  DynamicInAppUpdateService._internal();
  static final DynamicInAppUpdateService instance =
      DynamicInAppUpdateService._internal();

  static const Duration probeCooldown = Duration(hours: 6);
  static const Duration promptCooldown = Duration(hours: 24);

  PlayStoreUpdateProbe? _cachedProbe;

  @visibleForTesting
  PlayStoreProbeCallback? playStoreProbeOverride;

  @visibleForTesting
  DateTime Function()? clockOverride;

  DateTime _nowUtc() => (clockOverride?.call() ?? DateTime.now()).toUtc();

  @visibleForTesting
  void resetForTesting() {
    _cachedProbe = null;
    playStoreProbeOverride = null;
    clockOverride = null;
  }

  bool _isRunningUnderFlutterTest() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  /// Probes Play Core at most once every [probeCooldown] (unless [force] is true).
  Future<PlayStoreUpdateProbe> probePlayStore({bool force = false}) async {
    final nowMs = _nowUtc().millisecondsSinceEpoch;
    final lastProbeMs = SharedPrefsService.getPlayUpdateLastProbeMs();
    if (!force &&
        _cachedProbe != null &&
        lastProbeMs > 0 &&
        (nowMs - lastProbeMs) < probeCooldown.inMilliseconds) {
      return _cachedProbe!;
    }

    PlayStoreUpdateProbe result;
    if (playStoreProbeOverride != null) {
      try {
        result = await playStoreProbeOverride!();
      } catch (e) {
        debugPrint('DynamicInAppUpdateService probe override exception: $e');
        result = const PlayStoreUpdateProbe.unavailable();
      }
    } else if (_isRunningUnderFlutterTest() ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      result = const PlayStoreUpdateProbe.unavailable();
    } else {
      result = await _probeNativeAndroidPlayCore();
    }

    _cachedProbe = result;
    if (result.sourceKnown) {
      await SharedPrefsService.setPlayUpdateLastProbeMs(nowMs);
    }
    return result;
  }

  Future<PlayStoreUpdateProbe> _probeNativeAndroidPlayCore() async {
    try {
      final info = await InAppUpdate.checkForUpdate().timeout(
        const Duration(seconds: 4),
      );
      final available =
          info.updateAvailability == UpdateAvailability.updateAvailable;
      return PlayStoreUpdateProbe(
        sourceKnown: true,
        updateAvailable: available,
        availableVersionCode: info.availableVersionCode,
      );
    } catch (e) {
      debugPrint('DynamicInAppUpdateService Play Core probe notice: $e');
      return const PlayStoreUpdateProbe.unavailable();
    }
  }

  bool _isWithinPromptCooldown({DateTime? nowUtc}) {
    final lastPromptMs = SharedPrefsService.getOptionalUpdateLastPromptMs();
    if (lastPromptMs <= 0) return false;
    final elapsedMs = (nowUtc ?? _nowUtc()).millisecondsSinceEpoch - lastPromptMs;
    return elapsedMs < promptCooldown.inMilliseconds;
  }

  /// Combines live Play Core availability with `app_release_config` to decide
  /// whether an optional update dialog should be shown right now.
  Future<OptionalUpdateDecision> resolveOptionalUpdate({
    required AppReleaseConfig remoteConfig,
    required int currentVersionCode,
    bool forceProbe = false,
    DateTime? nowUtc,
  }) async {
    if (_isWithinPromptCooldown(nowUtc: nowUtc)) {
      return OptionalUpdateDecision(
        shouldPrompt: false,
        effectiveConfig: remoteConfig,
      );
    }

    final remoteSaysOptional =
        remoteConfig.isOptionalUpdateAvailable(currentVersionCode);
    final probe = await probePlayStore(force: forceProbe);

    if (probe.sourceKnown) {
      final playCode = probe.availableVersionCode ?? 0;
      final playHasNewer = probe.updateAvailable &&
          (playCode == 0 || playCode > currentVersionCode);

      if (playHasNewer) {
        final effectiveLatest = playCode > remoteConfig.latestVersionCode
            ? playCode
            : remoteConfig.latestVersionCode;
        final bumpedConfig = playCode > remoteConfig.latestVersionCode
            ? remoteConfig.copyWith(
                latestVersionCode: effectiveLatest,
                latestVersionName: 'الإصدار الجديد (#$effectiveLatest)',
              )
            : remoteConfig;
        return OptionalUpdateDecision(
          shouldPrompt: true,
          effectiveConfig: bumpedConfig,
          discoveredViaPlayCore: !remoteSaysOptional,
        );
      }

      // Play Core authoritatively reports no update available yet -> suppress
      // premature prompt even if admin already bumped `latest_version_code`.
      return OptionalUpdateDecision(
        shouldPrompt: false,
        effectiveConfig: remoteConfig,
        suppressedPrematureRemote: remoteSaysOptional,
      );
    }

    // Play Core unavailable (offline, sideloaded APK, non-Android, or unit test):
    // gracefully honor `app_release_config`.
    return OptionalUpdateDecision(
      shouldPrompt: remoteSaysOptional,
      effectiveConfig: remoteConfig,
    );
  }
}
