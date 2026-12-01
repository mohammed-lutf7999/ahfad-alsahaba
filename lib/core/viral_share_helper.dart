import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

typedef ViralShareDispatcher = Future<void> Function(
  Uint8List pngBytes,
  String caption,
);

/// Memory-safe high-DPI capture & native share helper for Plan 12 Viral Cards.
///
/// - Clamps capture pixelRatio strictly to `[2.0, 2.5]` to keep images crisp
///   while protecting 2–3 GB RAM Android phones from OOM crashes.
/// - Explicitly disposes `ui.Image` native textures in `finally`.
/// - Writes into `getTemporaryDirectory()` and purges stale temp PNGs (>1h).
class ViralShareHelper {
  ViralShareHelper._();

  static const String _tempPrefix = 'sahaba_viral_card_';

  @visibleForTesting
  static ViralShareDispatcher? shareDispatcherOverride;

  /// Computes a memory-safe pixel ratio in `[2.0, 2.5]` from device DPI.
  static double resolveSafePixelRatio(double devicePixelRatio) {
    if (!devicePixelRatio.isFinite || devicePixelRatio <= 0) return 2.0;
    return devicePixelRatio.clamp(2.0, 2.5).toDouble();
  }

  /// Captures a `RepaintBoundary` identified by [boundaryKey] into PNG bytes.
  static Future<Uint8List?> captureBoundaryToPng(
    GlobalKey boundaryKey, {
    required double devicePixelRatio,
  }) async {
    final renderObj = boundaryKey.currentContext?.findRenderObject();
    if (renderObj is! RenderRepaintBoundary) return null;

    final ratio = resolveSafePixelRatio(devicePixelRatio);
    ui.Image? image;
    try {
      image = await renderObj.toImage(pixelRatio: ratio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('ViralShareHelper capture error: $e');
      return null;
    } finally {
      image?.dispose();
    }
  }

  /// Shares PNG bytes via native OS share sheet and auto-cleans stale temp files.
  static Future<bool> shareCapturedPng(
    Uint8List pngBytes, {
    required String caption,
    String subject = 'معركة أحفاد الصحابة',
  }) async {
    if (pngBytes.isEmpty) return false;
    final override = shareDispatcherOverride;
    if (override != null) {
      await override(pngBytes, caption);
      return true;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      await cleanupStaleTempCards(tempDir);
      final file = File(
        '${tempDir.path}/$_tempPrefix${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: caption,
          subject: subject,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('ViralShareHelper shareCapturedPng error: $e');
      return false;
    }
  }

  /// Purges old temporary viral card PNGs older than [maxAge] so device storage
  /// is never wasted.
  @visibleForTesting
  static Future<int> cleanupStaleTempCards(
    Directory tempDir, {
    Duration maxAge = const Duration(hours: 1),
  }) async {
    var deleted = 0;
    try {
      if (!await tempDir.exists()) return 0;
      final cutoff = DateTime.now().subtract(maxAge);
      await for (final entity in tempDir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isNotEmpty
            ? entity.uri.pathSegments.last
            : '';
        if (!name.startsWith(_tempPrefix) || !name.endsWith('.png')) continue;
        try {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
            deleted++;
          }
        } catch (e) {
          debugPrint('ViralShareHelper temp delete skipped: $e');
        }
      }
    } catch (e) {
      debugPrint('ViralShareHelper cleanup scan skipped: $e');
    }
    return deleted;
  }
}
