import 'dart:math';

import 'interfaces/metadata_provider.dart';
import 'models/photo_entry.dart';

/// The order photos are shown in (Settings → Slideshow → Photo order; fork).
///
/// Stored as `photo_order` (one of [all]) and `photo_order_reverse` in the config.
class PhotoOrder {
  /// Random, every photo once before any repeats, newer ones tending to come
  /// first (the default).
  static const smartShuffle = 'smart_shuffle';

  /// Plain random: photos can repeat before others have been shown.
  static const shuffle = 'shuffle';

  /// By the date taken (EXIF, else the file date). Oldest first; reversed: newest first.
  static const date = 'date';

  /// By file name, A → Z (numbers in order: IMG_2 before IMG_10). Reversed: Z → A.
  static const name = 'name';

  /// By when the photo was added to the folder. Oldest first; reversed: newest first.
  static const added = 'added';

  /// Photos from the same place together, places nearest the frame first;
  /// reversed: furthest first. Without the frame's location the places are
  /// still grouped, in no particular order.
  static const location = 'location';

  static const all = [smartShuffle, shuffle, date, name, added, location];
  static const defaultOrder = smartShuffle;

  static String normalize(Object? value) =>
      all.contains(value) ? value as String : defaultOrder;

  /// Orders with a direction (the reverse switch).
  static bool hasDirection(String order) =>
      order == date || order == name || order == added || order == location;

  /// Orders that need every photo's EXIF data (date taken, GPS).
  static bool needsMetadata(String order) => order == date || order == location;

  /// Orders that go through the photos one after another in a fixed sequence.
  static bool isSequential(String order) => hasDirection(order);
}

/// Photos within this distance of a place's centre are grouped with it.
const double placeGroupRadiusKm = 25;

/// Sorts [photos] for a sequential [order] (see [PhotoOrder.isSequential]).
///
/// [origin] is the frame's own location, used by [PhotoOrder.location].
/// Ties are broken by path, so the result is always the same for the same input.
List<PhotoEntry> sortPhotos(
  List<PhotoEntry> photos,
  String order, {
  bool reverse = false,
  GpsCoordinates? origin,
}) {
  switch (order) {
    case PhotoOrder.date:
      return _sorted(photos, (a, b) => _takenDate(a).compareTo(_takenDate(b)), reverse);
    case PhotoOrder.added:
      return _sorted(photos, (a, b) => _addedDate(a).compareTo(_addedDate(b)), reverse);
    case PhotoOrder.name:
      return _sorted(photos, (a, b) => compareNatural(_baseName(a), _baseName(b)), reverse);
    case PhotoOrder.location:
      return _byLocation(photos, origin: origin, furthestFirst: reverse);
    default:
      return List.of(photos);
  }
}

DateTime _takenDate(PhotoEntry p) => p.captureDate ?? p.date;
DateTime _addedDate(PhotoEntry p) => p.addedDate ?? p.date;

String _baseName(PhotoEntry p) {
  final path = p.file.path;
  final slash = path.lastIndexOf(RegExp(r'[/\\]'));
  return slash >= 0 ? path.substring(slash + 1) : path;
}

List<PhotoEntry> _sorted(
  List<PhotoEntry> photos,
  int Function(PhotoEntry a, PhotoEntry b) compare,
  bool reverse,
) {
  final list = List.of(photos);
  list.sort((a, b) {
    var c = compare(a, b);
    if (reverse) c = -c;
    return c != 0 ? c : a.file.path.compareTo(b.file.path);
  });
  return list;
}

/// Case-insensitive comparison that orders runs of digits by their value
/// ("IMG_2" before "IMG_10").
int compareNatural(String a, String b) {
  final x = a.toLowerCase();
  final y = b.toLowerCase();
  var i = 0, j = 0;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i);
    final cy = y.codeUnitAt(j);
    if (_isDigit(cx) && _isDigit(cy)) {
      var ei = i, ej = j;
      while (ei < x.length && _isDigit(x.codeUnitAt(ei))) {
        ei++;
      }
      while (ej < y.length && _isDigit(y.codeUnitAt(ej))) {
        ej++;
      }
      final nx = x.substring(i, ei).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      final ny = y.substring(j, ej).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      if (nx.length != ny.length) return nx.length - ny.length;
      final c = nx.compareTo(ny);
      if (c != 0) return c;
      i = ei;
      j = ej;
    } else {
      if (cx != cy) return cx - cy;
      i++;
      j++;
    }
  }
  final rest = (x.length - i) - (y.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}

bool _isDigit(int c) => c >= 48 && c <= 57;

/// Great-circle distance in km.
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final h = sin(dLat / 2) * sin(dLat / 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
  return 2 * earthRadiusKm * asin(min(1.0, sqrt(h)));
}

class _Place {
  double sumLat = 0;
  double sumLon = 0;
  final List<PhotoEntry> photos = [];
  final int index;

  _Place(this.index);

  double get lat => sumLat / photos.length;
  double get lon => sumLon / photos.length;

  void add(PhotoEntry p) {
    photos.add(p);
    sumLat += p.latitude!;
    sumLon += p.longitude!;
  }
}

/// Groups photos into places (within [placeGroupRadiusKm] of the place's
/// centre), orders the places by their distance from [origin], and keeps each
/// place's photos in the order they were taken. Photos without a location come
/// last, oldest first. Without [origin] the places keep the order of their first
/// photo.
List<PhotoEntry> _byLocation(
  List<PhotoEntry> photos, {
  GpsCoordinates? origin,
  bool furthestFirst = false,
}) {
  final chronological = _sorted(photos, (a, b) => _takenDate(a).compareTo(_takenDate(b)), false);
  final places = <_Place>[];
  final unplaced = <PhotoEntry>[];

  for (final p in chronological) {
    if (!p.hasLocation) {
      unplaced.add(p);
      continue;
    }
    _Place? nearest;
    var nearestKm = double.infinity;
    for (final place in places) {
      final km = distanceKm(p.latitude!, p.longitude!, place.lat, place.lon);
      if (km < nearestKm) {
        nearestKm = km;
        nearest = place;
      }
    }
    if (nearest == null || nearestKm > placeGroupRadiusKm) {
      nearest = _Place(places.length);
      places.add(nearest);
    }
    nearest.add(p);
  }

  if (origin != null) {
    final km = {
      for (final place in places)
        place: distanceKm(origin.latitude, origin.longitude, place.lat, place.lon),
    };
    places.sort((a, b) {
      var c = km[a]!.compareTo(km[b]!);
      if (furthestFirst) c = -c;
      return c != 0 ? c : a.index - b.index;
    });
  }

  return [
    for (final place in places) ...place.photos,
    ...unplaced,
  ];
}
