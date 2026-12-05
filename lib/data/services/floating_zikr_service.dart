import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../local/shared_prefs_service.dart';
import '../models/quote_model.dart';
import 'app_control_service.dart';

/// Single authentic Zikr or Salaf quote displayed inside the Right-Edge Capsule
/// (both native Android overlay when closed and in-app capsule on all platforms).
class FloatingZikrEntry {
  final String badge;
  final String text;
  final String source;

  const FloatingZikrEntry({
    required this.badge,
    required this.text,
    required this.source,
  });

  Map<String, String> toJson() => {
        'badge': badge,
        'text': text,
        'source': source,
      };

  Quote toQuote() => Quote(
        id: 'zikr_${text.hashCode}',
        title: badge.replaceFirst('✨', '').trim(),
        author: source,
        text: text,
        reference: 'أذكار ومأثورات السلف',
      );
}

/// Coordinates the Opt-In Right-Edge Floating Zikr & Salaf Quote Capsule:
/// - On Android 8..16: native WindowManager overlay via `AlarmManager` (Zero-FGS)
///   that works even when the app is completely closed.
/// - On ALL platforms (Android + iOS): zero-permission serene in-app right-edge
///   capsule with automatic rate-limiting.
class FloatingZikrService {
  FloatingZikrService._internal();
  static final FloatingZikrService instance = FloatingZikrService._internal();

  static const MethodChannel _overlayChannel = MethodChannel(
    'com.ahfad.alsahaba.battle/overlay',
  );

  static const List<int> allowedIntervalsMinutes = [30, 60, 120, 180];

  static const List<FloatingZikrEntry> builtinAzkar = [
    FloatingZikrEntry(
      badge: '✨ ذكر وطمأنينة',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      source: 'متفق عليه • كلمتان حبيبتان إلى الرحمن',
    ),
    FloatingZikrEntry(
      badge: '✨ صلاة على النبي ﷺ',
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ أَجْمَعِينَ',
      source: 'صحيح مسلم',
    ),
    FloatingZikrEntry(
      badge: '✨ استغفار',
      text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ',
      source: 'سنن أبي داود والترمذي',
    ),
    FloatingZikrEntry(
      badge: '✨ كنز من الجنة',
      text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ الْعَلِيِّ الْعَظِيمِ',
      source: 'متفق عليه',
    ),
    FloatingZikrEntry(
      badge: '✨ توحيد وذكر',
      text: 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      source: 'متفق عليه',
    ),
    FloatingZikrEntry(
      badge: '✨ دعاء جامع',
      text: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      source: 'سورة البقرة: 201',
    ),
  ];

  List<FloatingZikrEntry> _pool = List<FloatingZikrEntry>.from(builtinAzkar);
  int _inAppCursor = 0;
  DateTime? _lastAutoShownAt;

  @visibleForTesting
  void resetForTesting() {
    _pool = List<FloatingZikrEntry>.from(builtinAzkar);
    _inAppCursor = 0;
    _lastAutoShownAt = null;
  }

  bool get isAndroidOverlaySupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Merges authentic Azkar with loaded Salaf quotes and persists the combined
  /// pool to `FlutterSharedPreferences` so native Android overlay reads it
  /// with zero Flutter engine wake-up.
  Future<void> syncQuotesIntoOverlayPool(List<Quote> quotes) async {
    final merged = <FloatingZikrEntry>[];
    final maxQuotes = quotes.take(12).toList();
    final maxLen =
        builtinAzkar.length > maxQuotes.length ? builtinAzkar.length : maxQuotes.length;
    for (var i = 0; i < maxLen; i++) {
      if (i < builtinAzkar.length) merged.add(builtinAzkar[i]);
      if (i < maxQuotes.length) {
        final q = maxQuotes[i];
        merged.add(
          FloatingZikrEntry(
            badge: '✨ قَبَس • ${q.title.trim()}',
            text: q.text.trim(),
            source: q.author.trim(),
          ),
        );
      }
    }
    _pool = merged.isNotEmpty ? merged : List<FloatingZikrEntry>.from(builtinAzkar);
    try {
      await SharedPrefsService.saveFloatingZikrPoolJson(
        jsonEncode(_pool.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('FloatingZikrService pool sync notice: $e');
    }
  }

  FloatingZikrEntry nextInAppEntry() {
    if (_pool.isEmpty) _pool = List<FloatingZikrEntry>.from(builtinAzkar);
    final entry = _pool[_inAppCursor % _pool.length];
    _inAppCursor = (_inAppCursor + 1) % _pool.length;
    return entry;
  }

  /// Rate-limits serene automatic in-app zikr capsules (max once per 4 minutes).
  bool shouldAutoShowInAppCapsule({DateTime? now}) {
    if (!AppControlService.instance.isFeatureEnabled('floating_zikr_capsule')) {
      return false;
    }
    if (!SharedPrefsService.getInAppZikrCapsuleEnabled()) return false;
    final current = now ?? DateTime.now();
    final last = _lastAutoShownAt;
    if (last != null && current.difference(last) < const Duration(minutes: 4)) {
      return false;
    }
    _lastAutoShownAt = current;
    return true;
  }

  Future<bool> canDrawSystemOverlay() async {
    if (!isAndroidOverlaySupported) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>('canDrawOverlays') ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FloatingZikrService canDrawOverlays notice: $e');
      return false;
    }
  }

  Future<bool> openSystemOverlaySettings() async {
    if (!isAndroidOverlaySupported) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>('openOverlaySettings') ??
          false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FloatingZikrService openOverlaySettings notice: $e');
      return false;
    }
  }

  Future<bool> syncSystemOverlaySchedule({
    required bool enabled,
    int? intervalMinutes,
  }) async {
    final safeInterval =
        (intervalMinutes ?? SharedPrefsService.getFloatingZikrIntervalMinutes())
            .clamp(15, 360);
    await SharedPrefsService.setFloatingZikrEnabled(enabled);
    await SharedPrefsService.setFloatingZikrIntervalMinutes(safeInterval);

    if (!isAndroidOverlaySupported) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>('syncSchedule', {
            'enabled': enabled,
            'intervalMinutes': safeInterval,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FloatingZikrService syncSchedule notice: $e');
      return false;
    }
  }

  Future<bool> previewSystemOverlay() async {
    if (!isAndroidOverlaySupported) return false;
    try {
      return await _overlayChannel.invokeMethod<bool>('previewOverlay') ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FloatingZikrService previewOverlay notice: $e');
      return false;
    }
  }

  /// Self-heals the native Android AlarmManager trigger if an OEM battery manager
  /// cleared it, and cancels it cleanly if admin disabled `floating_zikr_capsule`.
  Future<bool> ensureSystemOverlayArmed() async {
    if (!isAndroidOverlaySupported) return false;
    final adminAllowed =
        AppControlService.instance.isFeatureEnabled('floating_zikr_capsule');
    try {
      return await _overlayChannel.invokeMethod<bool>('ensureArmed', {
            'adminAllowed': adminAllowed,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('FloatingZikrService ensureArmed notice: $e');
      return false;
    }
  }
}
