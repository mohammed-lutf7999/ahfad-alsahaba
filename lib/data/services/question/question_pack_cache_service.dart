import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/supabase_config.dart';
import '../../local/shared_prefs_service.dart';
import '../../models/cms_models.dart';

/// Top-level Isolate function decoding either raw Gzipped bytes (verified by
/// Gzip Magic Bytes `0x1f 0x8b`) or plain UTF-8 JSON bytes into a Map.
/// Prevents Double-Gzip corruption if a CDN or proxy serves plain JSON.
Map<String, dynamic> decodeQuestionPackBytes(Uint8List bytes) {
  final bool isGzip =
      bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
  final List<int> rawJsonBytes = isGzip ? gzip.decode(bytes) : bytes;
  final String jsonStr = utf8.decode(rawJsonBytes);
  final dynamic decoded = jsonDecode(jsonStr);
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }
  return <String, dynamic>{};
}

/// Top-level Isolate function ensuring bytes are persisted as compact `.json.gz`.
Uint8List ensureGzipEncodedBytes(Uint8List bytes) {
  final bool isGzip =
      bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
  if (isGzip) return bytes;
  return Uint8List.fromList(gzip.encode(bytes));
}

typedef QuestionPackBytesFetcher = Future<Uint8List?> Function(
  String storagePath,
);

/// Offline-first, version-gated Gzip CDN Question Pack cache service (Plan 20 + v1.4.0).
///
/// - Downloads `.json.gz` packs from public Supabase Storage `question-packs`
///   bucket ONLY when `category.packVersion > cachedPackVersion`.
/// - Persists compressed `.json.gz` bytes directly on disk (deleting legacy
///   uncompressed `.json` after migration while remaining backward-compatible
///   for reading legacy `.json` files on upgrade).
/// - Decodes BOTH network & disk bytes inside an Isolate (`compute`) for zero
///   UI-thread jank on low-end Android devices.
/// - Supports gentle sequential background Delta Prefetch for visible outdated
///   packs without retaining decoded JSON Maps in RAM.
class QuestionPackCacheService {
  static final QuestionPackCacheService instance =
      QuestionPackCacheService._internal();
  QuestionPackCacheService._internal();

  final Map<String, Map<String, dynamic>> _memoryCache = {};
  final Map<String, Future<Map<String, dynamic>?>> _inFlightDownloads = {};
  Timer? _prefetchTimer;
  bool _prefetchInProgress = false;

  @visibleForTesting
  QuestionPackBytesFetcher? packBytesFetcherOverride;

  @visibleForTesting
  bool disableDiskCacheForTesting = false;

  @visibleForTesting
  Directory? diskCacheDirOverride;

  @visibleForTesting
  bool allowPrefetchInTests = false;

  bool get hasScheduledPrefetch => _prefetchTimer?.isActive ?? false;

  bool _isRunningUnderFlutterTest() {
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void resetForTesting() {
    cancelScheduledPrefetch();
    _prefetchInProgress = false;
    _memoryCache.clear();
    _inFlightDownloads.clear();
    packBytesFetcherOverride = null;
    disableDiskCacheForTesting = false;
    diskCacheDirOverride = null;
    allowPrefetchInTests = false;
  }

  /// Synchronous memory lookup for an already hydrated pack.
  Map<String, dynamic>? getCachedPackInMemory(String categoryId) =>
      _memoryCache[categoryId];

  /// Clears in-memory pack cache (for testing or forced reload).
  void clearMemoryCache([String? categoryId]) {
    if (categoryId != null) {
      _memoryCache.remove(categoryId);
    } else {
      _memoryCache.clear();
    }
  }

  /// Cancels any delayed background prefetch timer cleanly.
  void cancelScheduledPrefetch() {
    _prefetchTimer?.cancel();
    _prefetchTimer = null;
  }

  /// Schedules a gentle sequential background Delta Prefetch for visible
  /// categories whose server `packVersion` exceeds the local cached version.
  /// Isolated from Flutter tests by default to prevent `!timersPending`.
  void schedulePrefetchOutdatedPacks(
    Iterable<DynamicQuizCategoryData> categories, {
    Duration delay = const Duration(seconds: 2),
  }) {
    if (!allowPrefetchInTests && _isRunningUnderFlutterTest()) return;
    final candidates = _filterOutdatedVisibleCategories(categories);
    if (candidates.isEmpty) return;

    cancelScheduledPrefetch();
    _prefetchTimer = Timer(delay, () {
      _prefetchTimer = null;
      unawaited(prefetchOutdatedPacks(candidates));
    });
  }

  /// Downloads outdated visible packs sequentially onto compressed `.json.gz`
  /// disk storage WITHOUT pinning decoded JSON maps into RAM.
  Future<int> prefetchOutdatedPacks(
    Iterable<DynamicQuizCategoryData> categories,
  ) async {
    if (_prefetchInProgress) return 0;
    final candidates = _filterOutdatedVisibleCategories(categories);
    if (candidates.isEmpty) return 0;

    _prefetchInProgress = true;
    int prefetched = 0;
    try {
      for (final category in candidates) {
        final catId = category.id.trim();
        final cachedVer = SharedPrefsService.getCategoryPackVersion(catId);
        if (cachedVer >= category.packVersion) continue;
        final result = await _runCoalescedDownload(
          category,
          keepInMemory: false,
        );
        if (result != null) {
          prefetched++;
        }
      }
    } finally {
      _prefetchInProgress = false;
    }
    return prefetched;
  }

  List<DynamicQuizCategoryData> _filterOutdatedVisibleCategories(
    Iterable<DynamicQuizCategoryData> categories,
  ) {
    final result = <DynamicQuizCategoryData>[];
    for (final cat in categories) {
      final catId = cat.id.trim();
      if (catId.isEmpty) continue;
      if (!cat.isVisible || cat.isHiddenByAvailability) continue;
      if (cat.packVersion <= 0 || cat.packStoragePath.trim().isEmpty) continue;
      final cachedVer = SharedPrefsService.getCategoryPackVersion(catId);
      if (cachedVer < cat.packVersion) {
        result.add(cat);
      }
    }
    return result;
  }

  /// Ensures the latest pack for [category] is hydrated in memory & disk when
  /// `packVersion > 0` and `packStoragePath` is non-empty.
  /// Always falls back safely to local disk cache or `null` when offline.
  Future<Map<String, dynamic>?> ensurePackLoaded(
    DynamicQuizCategoryData category,
  ) async {
    final catId = category.id.trim();
    if (catId.isEmpty ||
        category.packVersion <= 0 ||
        category.packStoragePath.trim().isEmpty) {
      return null;
    }

    final cachedVersion = SharedPrefsService.getCategoryPackVersion(catId);
    if (cachedVersion >= category.packVersion) {
      if (_memoryCache.containsKey(catId)) {
        return _memoryCache[catId];
      }
      final fromDisk = await _readPackFromDisk(catId);
      if (fromDisk != null) {
        _memoryCache[catId] = fromDisk;
        return fromDisk;
      }
    }

    final downloaded = await _runCoalescedDownload(
      category,
      keepInMemory: true,
    );
    if (downloaded != null) {
      _memoryCache[catId] = downloaded;
    }
    return downloaded;
  }

  Future<Map<String, dynamic>?> _runCoalescedDownload(
    DynamicQuizCategoryData category, {
    required bool keepInMemory,
  }) async {
    final catId = category.id.trim();
    final inFlight = _inFlightDownloads[catId];
    if (inFlight != null) {
      final res = await inFlight;
      if (keepInMemory && res != null) {
        _memoryCache[catId] = res;
      }
      return res;
    }

    final task = _downloadAndCachePack(category, keepInMemory: keepInMemory);
    _inFlightDownloads[catId] = task;
    try {
      return await task;
    } finally {
      if (identical(_inFlightDownloads[catId], task)) {
        _inFlightDownloads.remove(catId);
      }
    }
  }

  Future<Map<String, dynamic>?> _downloadAndCachePack(
    DynamicQuizCategoryData category, {
    required bool keepInMemory,
  }) async {
    final catId = category.id.trim();
    final path = category.packStoragePath.trim();
    try {
      final Uint8List? bytes = packBytesFetcherOverride != null
          ? await packBytesFetcherOverride!(path)
          : await _fetchPackBytesFromStorage(path);
      if (bytes == null || bytes.isEmpty) {
        return keepInMemory ? _fallbackToLocalDisk(catId) : null;
      }

      final Map<String, dynamic> decoded =
          await compute(decodeQuestionPackBytes, bytes);
      if (decoded.isEmpty || decoded['levels'] is! Map) {
        return keepInMemory ? _fallbackToLocalDisk(catId) : null;
      }

      if (keepInMemory) {
        _memoryCache[catId] = decoded;
      }
      final Uint8List gzBytes = await compute(ensureGzipEncodedBytes, bytes);
      await _writeCompressedPackToDisk(catId, gzBytes);
      await SharedPrefsService.setCategoryPackVersion(
        catId,
        category.packVersion,
      );
      return decoded;
    } catch (e) {
      debugPrint('QuestionPackCacheService offline fallback for $catId: $e');
      return keepInMemory ? _fallbackToLocalDisk(catId) : null;
    }
  }

  Future<Map<String, dynamic>?> _fallbackToLocalDisk(String catId) async {
    if (_memoryCache.containsKey(catId)) return _memoryCache[catId];
    final diskPack = await _readPackFromDisk(catId);
    if (diskPack != null) {
      _memoryCache[catId] = diskPack;
    }
    return diskPack;
  }

  Future<Uint8List?> _fetchPackBytesFromStorage(String storagePath) async {
    final cleanPath = storagePath.replaceFirst(RegExp(r'^/+'), '');
    final uri = Uri.parse(
      '${SupabaseConfig.supabaseUrl}/storage/v1/object/public/question-packs/$cleanPath',
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..autoUncompress = false;
    try {
      final request = await client.getUrl(uri).timeout(
            const Duration(seconds: 8),
          );
      final response = await request.close().timeout(
            const Duration(seconds: 10),
          );
      if (response.statusCode != 200) {
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  Future<Directory?> _packsDirectory() async {
    if (kIsWeb || disableDiskCacheForTesting) return null;
    try {
      final baseDir =
          diskCacheDirOverride ?? await getApplicationDocumentsDirectory();
      final packsDir = Directory(
        '${baseDir.path}${Platform.pathSeparator}question_packs',
      );
      if (!await packsDir.exists()) {
        await packsDir.create(recursive: true);
      }
      return packsDir;
    } catch (_) {
      return null;
    }
  }

  Future<File?> _packGzFile(String catId) async {
    final dir = await _packsDirectory();
    if (dir == null) return null;
    return File('${dir.path}${Platform.pathSeparator}$catId.json.gz');
  }

  Future<File?> _packLegacyJsonFile(String catId) async {
    final dir = await _packsDirectory();
    if (dir == null) return null;
    return File('${dir.path}${Platform.pathSeparator}$catId.json');
  }

  /// Writes compact `.json.gz` bytes to disk and cleans up any legacy `.json` file.
  Future<void> _writeCompressedPackToDisk(
    String catId,
    Uint8List gzBytes,
  ) async {
    final gzFile = await _packGzFile(catId);
    if (gzFile == null) return;
    try {
      await gzFile.writeAsBytes(gzBytes, flush: true);
      final legacyFile = await _packLegacyJsonFile(catId);
      if (legacyFile != null && await legacyFile.exists()) {
        await legacyFile.delete();
      }
    } catch (e) {
      debugPrint('QuestionPackCacheService write notice: $e');
    }
  }

  /// Reads `.json.gz` (or legacy `.json` for seamless v1.3.1 upgrade) and
  /// decodes off the UI thread via `compute(decodeQuestionPackBytes, bytes)`.
  Future<Map<String, dynamic>?> _readPackFromDisk(String catId) async {
    final gzFile = await _packGzFile(catId);
    final legacyFile = await _packLegacyJsonFile(catId);
    try {
      File? target;
      if (gzFile != null && await gzFile.exists()) {
        target = gzFile;
      } else if (legacyFile != null && await legacyFile.exists()) {
        target = legacyFile;
      }
      if (target == null) return null;

      final bytes = await target.readAsBytes();
      if (bytes.isEmpty) return null;
      final decoded = await compute(decodeQuestionPackBytes, bytes);
      return decoded.isNotEmpty ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
