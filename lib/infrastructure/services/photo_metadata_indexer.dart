import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/interfaces/metadata_provider.dart';
import '../../domain/interfaces/photo_repository.dart';
import '../../domain/models/photo_entry.dart';
import 'exif_metadata_provider.dart';

/// Reads the EXIF metadata files at [paths]; one result per path, in order.
typedef ExifBatchReader = Future<List<ExifMetadata>> Function(List<String> paths);

/// Reads the date taken and GPS of every photo in the background (fork), for
/// the photo orders that need them ("date taken" and "place"). The slideshow
/// otherwise reads them only when a photo is shown.
///
/// Results are kept in `exif_cache.json` in the app's data folder (by path,
/// size and file date), so each photo is read once, not on every start.
/// Files are read in small batches on a separate isolate, so the slideshow
/// doesn't stutter.
class PhotoMetadataIndexer {
  final PhotoRepository _repository;
  final ExifBatchReader _read;
  final Future<Directory> Function() _docs;
  final _log = Logger('PhotoMetadataIndexer');

  static const _batchSize = 20;

  Map<String, dynamic>? _cache;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  PhotoMetadataIndexer({
    required PhotoRepository repository,
    ExifBatchReader? reader,
    Future<Directory> Function()? documentsDirectory,
  })  : _repository = repository,
        _read = reader ?? _readInIsolate,
        _docs = documentsDirectory ?? getApplicationDocumentsDirectory;

  /// Starts reading any photos not read yet. Returns straight away; cheap to
  /// call often.
  void ensureIndexed() {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    if (_repository.photos.every((p) => p.exifLoaded)) return;
    _running = true;
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      do {
        _again = false;
        await _indexOnce();
      } while (_again && !_disposed);
    } catch (e, st) {
      _log.warning('Indexing photo metadata failed', e, st);
    } finally {
      _running = false;
    }
  }

  static String _stamp(PhotoEntry p) => '${p.sizeBytes}:${p.date.millisecondsSinceEpoch}';

  Future<void> _indexOnce() async {
    final cache = _cache ??= await _loadCache();
    final todo = _repository.photos.where((p) => !p.exifLoaded).toList();
    if (todo.isEmpty) return;

    var fromCache = 0;
    final toRead = <PhotoEntry>[];
    for (final p in todo) {
      final hit = cache[p.file.path];
      if (hit is Map && hit['s'] == _stamp(p)) {
        p.setExifMetadata(
          captureDate: hit['d'] is int ? DateTime.fromMillisecondsSinceEpoch(hit['d'] as int) : null,
          latitude: (hit['la'] as num?)?.toDouble(),
          longitude: (hit['lo'] as num?)?.toDouble(),
        );
        fromCache++;
      } else {
        toRead.add(p);
      }
    }
    _log.info('Photo metadata: $fromCache from cache, ${toRead.length} to read');

    for (var i = 0; i < toRead.length && !_disposed; i += _batchSize) {
      final end = i + _batchSize < toRead.length ? i + _batchSize : toRead.length;
      final batch = toRead.sublist(i, end);
      final results = await _read([for (final p in batch) p.file.path]);
      for (var j = 0; j < batch.length; j++) {
        final p = batch[j];
        final m = j < results.length ? results[j] : const ExifMetadata();
        // The slideshow may have read it meanwhile; either way it's the same file.
        if (!p.exifLoaded) {
          p.setExifMetadata(
            captureDate: m.captureDate,
            latitude: m.location?.latitude,
            longitude: m.location?.longitude,
          );
        }
        cache[p.file.path] = {
          's': _stamp(p),
          if (p.captureDate != null) 'd': p.captureDate!.millisecondsSinceEpoch,
          if (p.latitude != null) 'la': p.latitude,
          if (p.longitude != null) 'lo': p.longitude,
        };
      }
    }

    if (toRead.isNotEmpty || fromCache > 0) {
      // Forget photos that are no longer there.
      final here = {for (final p in _repository.photos) p.file.path};
      cache.removeWhere((path, _) => !here.contains(path));
      await _saveCache(cache);
    }
  }

  Future<File> _cacheFile() async => File('${(await _docs()).path}/exif_cache.json');

  Future<Map<String, dynamic>> _loadCache() async {
    try {
      final file = await _cacheFile();
      if (await file.exists()) {
        final data = jsonDecode(await file.readAsString());
        if (data is Map<String, dynamic>) return data;
      }
    } catch (e) {
      _log.warning('Could not read the metadata cache: $e');
    }
    return <String, dynamic>{};
  }

  Future<void> _saveCache(Map<String, dynamic> cache) async {
    try {
      final file = await _cacheFile();
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(cache), flush: true);
      await tmp.rename(file.path);
    } catch (e) {
      _log.warning('Could not save the metadata cache: $e');
    }
  }

  void dispose() {
    _disposed = true;
  }
}

Future<List<ExifMetadata>> _readInIsolate(List<String> paths) {
  return Isolate.run(() async {
    final provider = ExifMetadataProvider();
    return [for (final path in paths) await provider.getExifMetadata(File(path))];
  });
}
