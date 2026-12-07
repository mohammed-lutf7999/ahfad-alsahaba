import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_routes.dart';
import '../local/shared_prefs_service.dart';
import '../models/quote_model.dart';
import '../models/share_card_data_model.dart';

/// Coordinates Plan 12 Viral Growth features:
/// 1. Native Android «مخطوطة اليوم» AppWidget sync & one-tap Pin request.
/// 2. Deep-link routing (`sahaba://quick-challenge`, `sahaba://library`, `sahaba://conquest`).
/// 3. Privacy-preserving local share metrics (zero PII, zero extra cloud writes).
class ViralGrowthService {
  ViralGrowthService._internal();
  static final ViralGrowthService instance = ViralGrowthService._internal();

  static const MethodChannel _widgetChannel = MethodChannel(
    'com.ahfad.alsahaba.battle/widget',
  );

  bool _channelInitialized = false;
  String? _pendingDeepLinkUri;
  void Function(String route)? _liveRouteDispatcher;

  @visibleForTesting
  void resetForTesting() {
    _channelInitialized = false;
    _pendingDeepLinkUri = null;
    _liveRouteDispatcher = null;
  }

  /// Registers the native `onDeepLink` callback and reads any cold-start URI.
  Future<void> initDeepLinkBridge() async {
    if (_channelInitialized) return;
    _channelInitialized = true;

    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final raw = call.arguments?.toString().trim();
        if (raw != null && raw.isNotEmpty) {
          _enqueueOrDispatchDeepLink(raw);
        }
      }
    });

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final initial =
          await _widgetChannel.invokeMethod<String>('getInitialDeepLink');
      if (initial != null && initial.trim().isNotEmpty) {
        _enqueueOrDispatchDeepLink(initial.trim());
      }
    } on MissingPluginException {
      // Safe fallback in unit tests or unsupported platforms
    } catch (e) {
      debugPrint('ViralGrowthService getInitialDeepLink notice: $e');
    }
  }

  void _enqueueOrDispatchDeepLink(String rawUri) {
    final route = resolveRouteForDeepLink(rawUri);
    if (route == null) return;
    final dispatcher = _liveRouteDispatcher;
    if (dispatcher != null) {
      dispatcher(route);
    } else {
      _pendingDeepLinkUri = rawUri;
    }
  }

  /// Resolves a `sahaba://` deep-link URI into an internal [AppRoutes] name.
  static String? resolveRouteForDeepLink(String? rawUri) {
    if (rawUri == null) return null;
    final cleaned = rawUri.trim();
    if (cleaned.isEmpty) return null;
    final uri = Uri.tryParse(cleaned);
    if (uri == null || uri.scheme.toLowerCase() != 'sahaba') return null;

    final target = uri.host.isNotEmpty
        ? uri.host.toLowerCase()
        : uri.path.replaceAll('/', '').toLowerCase();
    switch (target) {
      case 'quick-challenge':
      case 'quick_challenge':
      case 'daily':
        return AppRoutes.dailyChallenge;
      case 'library':
      case 'azkar':
        return AppRoutes.library;
      case 'conquest':
      case 'campaign':
        return AppRoutes.conquestMap;
      case 'oasis':
      case 'puzzle-oasis':
      case 'puzzle_oasis':
      case 'puzzles':
        return AppRoutes.puzzleOasis;
      case 'challenge':
      case 'multiplayer':
        return AppRoutes.challenge;
      default:
        return null;
    }
  }

  /// Flushes any cold-start or background `sahaba://` deep link once `HomeScreen`
  /// is mounted, and binds a live dispatcher for warm intents.
  void attachHomeDeepLinkHandler(BuildContext context) {
    unawaited(initDeepLinkBridge());
    _liveRouteDispatcher = (route) {
      if (!context.mounted) return;
      final nav = Navigator.of(context);
      nav.popUntil((r) => r.isFirst);
      nav.pushNamed(route);
    };

    final pending = _pendingDeepLinkUri;
    if (pending != null) {
      _pendingDeepLinkUri = null;
      final route = resolveRouteForDeepLink(pending);
      if (route != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          Navigator.of(context).pushNamed(route);
        });
      }
    }
  }

  void detachHomeDeepLinkHandler() {
    _liveRouteDispatcher = null;
  }

  /// Persists the current daily quote (and a compact pool for zero-engine cycling)
  /// into `FlutterSharedPreferences`, then asks native Android to redraw the widget.
  Future<void> syncDailyQuoteToWidget(
    Quote quote, {
    List<Quote>? pool,
  }) async {
    try {
      await SharedPrefsService.saveCachedDailyWidgetQuote(
        title: quote.title,
        text: quote.text,
        author: quote.author,
        reference: quote.reference,
        poolJson: pool != null && pool.isNotEmpty
            ? jsonEncode(
                pool.take(15).map((q) => {
                      'title': q.title,
                      'text': q.text,
                      'author': q.author,
                      'reference': q.reference,
                    }).toList(),
              )
            : null,
      );
      await triggerNativeWidgetRefresh();
    } catch (e) {
      debugPrint('ViralGrowthService syncDailyQuoteToWidget notice: $e');
    }
  }

  /// Triggers an immediate native redraw of all pinned «مخطوطة اليوم» widgets.
  Future<bool> triggerNativeWidgetRefresh() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _widgetChannel.invokeMethod<bool>('updateWidget');
      return res ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('ViralGrowthService updateWidget notice: $e');
      return false;
    }
  }

  /// Requests Android 8+ (API 26+) to pin the «مخطوطة اليوم» widget directly to
  /// the user's home screen with one tap.
  Future<bool> requestPinDailyWisdomWidget() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _widgetChannel.invokeMethod<bool>('requestPinWidget');
      return res ?? false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('ViralGrowthService requestPinWidget notice: $e');
      return false;
    }
  }

  /// Records a privacy-preserving local share event (no PII, zero cloud cost).
  Future<int> recordLocalShareEvent(ShareCardKind kind) async {
    return SharedPrefsService.incrementViralShareCount(kind.wireKey);
  }

  /// Returns local share counts per [ShareCardKind].
  Map<String, int> getLocalShareStats() {
    return SharedPrefsService.getViralShareCounts();
  }
}
