import '../models/photo_entry.dart';

abstract class PlaylistStrategy {
  /// Selects the next photo to display from the list of available photos.
  /// [availablePhotos] is the list of all photos on the device.
  /// [history] is a list of recently shown photos (optional context).
  PhotoEntry? nextPhoto(List<PhotoEntry> availablePhotos);
  
  /// Returns a unique identifier for this strategy (e.g. "weighted_freshness")
  String get id;
  
  /// Returns a human readable name (e.g. "Smart Shuffle")
  String get name;
}

/// A strategy that keeps its place across app restarts (fork). PhotoService
/// calls [restoreState] once before asking for the first photo.
abstract class PersistentPlaylistStrategy {
  Future<void> restoreState();
}

/// Where a [PersistentPlaylistStrategy] keeps its state.
abstract class PlaylistStateStore {
  Future<Map<String, dynamic>?> load();
  Future<void> save(Map<String, dynamic> state);
}
