import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../domain/interfaces/photo_repository.dart';
import '../../domain/interfaces/metadata_provider.dart';
import '../../domain/interfaces/storage_provider.dart';
import '../../domain/interfaces/config_provider.dart';
import '../../domain/models/photo_entry.dart';

const PermissionRequestOption _devicePhotoPermissionRequest =
    PermissionRequestOption(
      androidPermission: AndroidPermission(
        type: RequestType.image,
        mediaLocation: false,
      ),
    );

/// A PhotoRepository that can switch between FileSystem and MediaStore sources.
/// 
/// - For 'app_folder' and 'local_folder': Uses FileSystem scanning
/// - For 'device_photos': Uses Android MediaStore API
class HybridPhotoRepository implements PhotoRepository {
  final StorageProvider _storageProvider;
  final MetadataProvider _metadataProvider;
  final ConfigProvider _config;
  final _log = Logger('HybridPhotoRepository');

  List<PhotoEntry> _photos = [];
  final _photosController = StreamController<void>.broadcast();
  
  // FileSystem mode resources
  StreamSubscription? _dirWatcher;
  
  // MediaStore mode resources
  String? _selectedAlbumId;
  bool _watchingMediaStore = false;
  Future<void> _watchChange = Future.value(); // starts and stops, one at a time
  Timer? _mediaChangeTimer;
  DateTime? _firstMediaChange; // of the burst being waited out
  Future<void>? _mediaScan; // the running scan, if any
  bool _mediaScanAgain = false;

  /// Goes up when the source or album changes, and on dispose, so that a scan
  /// still running for the old one is thrown away.
  int _generation = 0;
  bool _disposed = false;

  /// How long MediaStore has to be quiet before the photos are read again. One
  /// file causes several notifications, and a sync can deliver many files.
  final Duration _mediaChangeDelay;

  /// The longest a steady stream of changes can put that off.
  final Duration _mediaChangeMaxDelay;

  HybridPhotoRepository({
    required StorageProvider storageProvider,
    required MetadataProvider metadataProvider,
    required ConfigProvider configProvider,
    Duration mediaChangeDelay = const Duration(seconds: 3),
    Duration mediaChangeMaxDelay = const Duration(seconds: 30),
  })  : _storageProvider = storageProvider,
        _metadataProvider = metadataProvider,
        _config = configProvider,
        _mediaChangeDelay = mediaChangeDelay,
        _mediaChangeMaxDelay = mediaChangeMaxDelay;

  @override
  List<PhotoEntry> get photos => List.unmodifiable(_photos);

  @override
  Stream<void> get onPhotosChanged => _photosController.stream;
  
  bool get _useMediaStore => _config.activeSourceType == 'device_photos';

  @override
  Future<void> initialize() async {
    _log.info("Initializing HybridPhotoRepository...");
    await _scan();
  }
  
  @override
  Future<void> reinitialize() async {
    _log.info("Reinitializing HybridPhotoRepository...");
    
    // 1. Clean up ALL old resources
    await _cleanup();
    
    // 2. Clear photo list
    _photos = [];
    
    // 3. Scan with new configuration
    await _scan();
  }
  
  /// Clean up all resources (watchers, listeners)
  Future<void> _cleanup() async {
    // Stop MediaStore notifications, and drop any scan under way
    _generation++;
    _mediaScanAgain = false;
    _cancelMediaChangeTimer();
    final stopped = _setWatchingMediaStore(false);

    // Stop FileSystem watcher
    await _dirWatcher?.cancel();
    _dirWatcher = null;

    await stopped;
  }
  
  /// Scan photos based on current configuration
  Future<void> _scan() async {
    if (_useMediaStore) {
      final generation = _generation;
      // Before the scan, so that nothing added during it is missed.
      await _setWatchingMediaStore(true);
      if (generation != _generation) return;
      await _scanMediaStore();
      // Again in case it was refused before the scan asked for the permission
      // (does nothing if it's already on).
      if (generation == _generation) await _setWatchingMediaStore(true);
    } else {
      await _scanFileSystem();
      _setupFileWatcher();
    }
  }

  // ============================================================
  // FileSystem Mode (App Folder / Local Folder)
  // ============================================================

  void _setupFileWatcher() async {
    try {
      final localDir = await _storageProvider.getPhotoDirectory();
      _dirWatcher = localDir.watch(
        events: FileSystemEvent.all,
        recursive: true,
      ).listen((event) {
        bool shouldScan = false;
        
        if (event is FileSystemMoveEvent) {
          if (event.destination != null && !_isPartFile(event.destination!)) {
            shouldScan = true;
          }
          if (!_isPartFile(event.path)) {
            shouldScan = true;
          }
        } else {
          if (!_isPartFile(event.path)) {
            shouldScan = true;
          }
        }

        if (shouldScan) {
          _log.info("File change detected: ${event.type} ${event.path}");
          _scanFileSystem();
        }
      });
    } catch (e) {
      _log.warning("File watching not supported or failed", e);
    }
  }

  bool _isPartFile(String path) => path.endsWith('.part');

  Future<void> _scanFileSystem() async {
    try {
      final localDir = await _storageProvider.getPhotoDirectory();
      _log.fine("Scanning photos in: ${localDir.path}");
      
      if (!await localDir.exists()) {
        _log.info("Photo directory does not exist yet.");
        _photos = [];
        _photosController.add(null);
        return;
      }

      final files = localDir
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .toList()
        ..sort((left, right) => left.path.compareTo(right.path));
      final newPhotos = <PhotoEntry>[];

      for (var file in files) {
        if (_isImage(file.path) && !file.path.endsWith('.part')) {
          // Preserve existing PhotoEntry instances to maintain runtime state
          final existingIndex = _photos.indexWhere((p) => p.file.path == file.path);

          if (existingIndex != -1) {
            newPhotos.add(_photos[existingIndex]);
          } else {
            // Only get file stats (EXIF loaded lazily when displayed)
            final stat = await file.stat();
            newPhotos.add(PhotoEntry(
              file: file,
              date: stat.modified,  // File date for shuffle algorithm
              sizeBytes: stat.size,
              // The status-change time is when the file was written here
              // (copied or synced in); its modified time is usually kept from
              // the original, so it isn't "added".
              addedDate: stat.changed,
            ));
          }
        }
      }
      
      _photos = newPhotos;
      _log.info("Scanned ${_photos.length} photos from filesystem.");
      _photosController.add(null);
      
    } catch (e) {
      _log.severe("Error scanning photos from filesystem", e);
    }
  }

  // ============================================================
  // MediaStore Mode (Device Photos)
  // ============================================================
  
  /// Turns MediaStore's change notifications on or off. Adding the callback
  /// isn't enough: photo_manager only listens to Android between
  /// startChangeNotify and stopChangeNotify.
  Future<void> _setWatchingMediaStore(bool on) {
    return _watchChange = _watchChange.then((_) async {
      if (on == _watchingMediaStore) return;
      try {
        if (on) {
          PhotoManager.addChangeCallback(_onMediaStoreChanged);
          await PhotoManager.startChangeNotify();
          _watchingMediaStore = true;
        } else {
          _watchingMediaStore = false;
          PhotoManager.removeChangeCallback(_onMediaStoreChanged);
          await PhotoManager.stopChangeNotify();
        }
      } catch (e) {
        if (on) PhotoManager.removeChangeCallback(_onMediaStoreChanged);
        _log.warning("Could not turn MediaStore notifications ${on ? 'on' : 'off'}", e);
      }
    });
  }

  void _cancelMediaChangeTimer() {
    _mediaChangeTimer?.cancel();
    _mediaChangeTimer = null;
    _firstMediaChange = null;
  }

  /// Waits for a burst of changes to end, then reads the photos again.
  void _onMediaStoreChanged(MethodCall call) {
    if (_disposed || !_useMediaStore) return;
    final now = DateTime.now();
    final first = _firstMediaChange ??= now;
    final left = _mediaChangeMaxDelay - now.difference(first);
    final delay = left < _mediaChangeDelay ? left : _mediaChangeDelay;
    _mediaChangeTimer?.cancel();
    _mediaChangeTimer = Timer(delay.isNegative ? Duration.zero : delay, () {
      _cancelMediaChangeTimer();
      unawaited(_rescanAfterMediaChange());
    });
  }

  Future<void> _rescanAfterMediaChange() async {
    final generation = _generation;
    try {
      // Only look: _scanMediaStore asks, and a change to the media library is
      // no reason to put a permission prompt on the screen.
      final permission = await PhotoManager.getPermissionState(
        requestOption: _devicePhotoPermissionRequest,
      );
      if (!permission.hasAccess || generation != _generation) return;
      _log.info("MediaStore changed, reading the photos again");
      await _scanMediaStore();
    } catch (e) {
      _log.warning("Could not read the photos after a MediaStore change", e);
    }
  }

  /// Reads the photos from MediaStore. One scan runs at a time; if this is
  /// called during one, another follows it.
  Future<void> _scanMediaStore() {
    _mediaScanAgain = true;
    return _mediaScan ??= () async {
      try {
        while (_mediaScanAgain && !_disposed) {
          _mediaScanAgain = false;
          await _scanMediaStoreOnce();
        }
      } finally {
        _mediaScan = null;
      }
    }();
  }

  Future<void> _scanMediaStoreOnce() async {
    final generation = _generation;
    try {
      // Request permission
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: _devicePhotoPermissionRequest,
      );
      if (generation != _generation) return;
      if (!permission.hasAccess) {
        _log.warning("Photo permission not granted");
        _photos = [];
        _photosController.add(null);
        return;
      }
      
      // Load selected album from config (persistence across restarts)
      final sourceConfig = _config.getSourceConfig('device_photos');
      _selectedAlbumId = sourceConfig['albumId'] as String?;
      _log.fine("Loaded album selection from config: $_selectedAlbumId");
      
      // Get the selected album or use all photos
      List<AssetEntity> assets;
      
      // Common filter options for all album queries
      final filterOption = FilterOptionGroup(
        imageOption: const FilterOption(
          sizeConstraint: SizeConstraint(ignoreSize: true),
        ),
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      );
      
      if (_selectedAlbumId != null) {
        // Get specific album - must use same filterOption for proper SQL generation
        final albums = await PhotoManager.getAssetPathList(
          type: RequestType.image,
          filterOption: filterOption,
        );
        _log.fine("Available albums: ${albums.map((a) => '${a.name}(${a.id})').join(', ')}");
        
        // Find the selected album, or null if not found
        AssetPathEntity? album;
        try {
          album = albums.firstWhere((a) => a.id == _selectedAlbumId);
          _log.fine("Found matching album: ${album.name}");
        } catch (e) {
          _log.warning("Selected album not found: $_selectedAlbumId, falling back to all photos");
          album = null;
        }
        
        if (album != null) {
          final count = await album.assetCountAsync;
          _log.fine("Album '${album.name}' has $count photos");
          if (count > 0) {
            assets = await album.getAssetListRange(start: 0, end: count);
          } else {
            if (generation != _generation) return;
            // Album is empty
            _log.info("Selected album is empty");
            _photos = [];
            _photosController.add(null);
            return;
          }
        } else {
          // Album not found - fall through to get all photos
          _selectedAlbumId = null;
          assets = await _getAllPhotos();
        }
      } else {
        assets = await _getAllPhotos();
      }
      
      _log.fine("Found ${assets.length} assets in MediaStore");
      
      // Convert AssetEntity to PhotoEntry
      final newPhotos = <PhotoEntry>[];
      final known = {for (final p in _photos) p.file.path: p};
      
      for (final asset in assets) {
        // Get the actual file
        final File? file;
        try {
          file = await asset.file;
        } catch (e) {
          // Deleted since the list was read; the others still count.
          _log.fine("No file for asset ${asset.id}: $e");
          continue;
        }
        if (generation != _generation) return;
        if (file == null) continue;
        
        // Preserve existing PhotoEntry instances, unless the file has changed:
        // then its EXIF has to be read again.
        final existing = known[file.path];
        
        if (existing != null &&
            existing.date == asset.modifiedDateTime &&
            existing.sizeBytes == asset.width * asset.height) {
          newPhotos.add(existing);
        } else {
          // modifiedDateTime is only used by the shuffle algorithm.
          //
          // The capture date and GPS are NOT taken from MediaStore: its
          // createDateTime is the date the file was added to the media index
          // (seen on an Android 8 frame: every photo showed the day it was
          // first indexed). Leaving the EXIF metadata unloaded makes the
          // slideshow read DateTimeOriginal and GPS from the file itself when
          // the photo is shown (ExifMetadataProvider).
          final entry = PhotoEntry(
            file: file,
            date: asset.modifiedDateTime,  // File date for shuffle algorithm
            sizeBytes: asset.width * asset.height,  // Approximate size from dimensions
            // MediaStore's create date is when the file was added to the index.
            addedDate: asset.createDateTime,
          );
          newPhotos.add(entry);
        }
      }
      
      if (generation != _generation) return;
      _photos = newPhotos;
      _log.info("Scanned ${_photos.length} photos from MediaStore.");
      _photosController.add(null);
      
    } catch (e) {
      _log.severe("Error scanning photos from MediaStore", e);
    }
  }
  
  /// Helper to get all photos from MediaStore
  Future<List<AssetEntity>> _getAllPhotos() async {
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: FilterOptionGroup(
        imageOption: const FilterOption(
          sizeConstraint: SizeConstraint(ignoreSize: true),
        ),
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );
    
    if (albums.isEmpty) {
      _log.info("No photo albums found");
      return [];
    }
    
    // Use "Recent" or first album (contains all photos)
    final allPhotosAlbum = albums.first;
    final count = await allPhotosAlbum.assetCountAsync;
    return allPhotosAlbum.getAssetListRange(start: 0, end: count);
  }
  
  /// Set the album to scan (for Device Photos mode)
  void setSelectedAlbum(String? albumId) {
    _selectedAlbumId = albumId;
    // Store in config for persistence (including null for "all photos")
    _config.setSourceConfig('device_photos', {'albumId': albumId});
    // Trigger rescan with new album selection
    _generation++;
    _scanMediaStore();
  }
  
  /// Get available albums (for UI picker)
  Future<List<AssetPathEntity>> getAvailableAlbums() async {
    final permission = await PhotoManager.requestPermissionExtend(
      requestOption: _devicePhotoPermissionRequest,
    );
    if (!permission.hasAccess) return [];
    
    return PhotoManager.getAssetPathList(type: RequestType.image);
  }

  // ============================================================
  // Common
  // ============================================================

  bool _isImage(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.jpg') || 
           lower.endsWith('.jpeg') || 
           lower.endsWith('.png') || 
           lower.endsWith('.webp');
  }

  @override
  void dispose() {
    _disposed = true;
    _cleanup();
    _photosController.close();
  }
}
