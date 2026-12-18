import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/interfaces/metadata_provider.dart';
import 'package:open_photo_frame/domain/models/photo_entry.dart';
import 'package:open_photo_frame/domain/photo_order.dart';

PhotoEntry photo(
  String name, {
  DateTime? fileDate,
  DateTime? taken,
  DateTime? added,
  double? lat,
  double? lon,
}) {
  final p = PhotoEntry(
    file: File('/photos/$name'),
    date: fileDate ?? DateTime(2020),
    sizeBytes: 1,
    addedDate: added,
  );
  p.setExifMetadata(captureDate: taken, latitude: lat, longitude: lon);
  return p;
}

List<String> names(List<PhotoEntry> list) => [for (final p in list) p.file.path.split('/').last];

void main() {
  group('compareNatural', () {
    test('orders numbers by value and ignores case', () {
      final list = ['IMG_10.jpg', 'img_2.jpg', 'IMG_1.jpg', 'b.jpg', 'A.jpg', 'IMG_002b.jpg'];
      list.sort(compareNatural);
      expect(list, ['A.jpg', 'b.jpg', 'IMG_1.jpg', 'img_2.jpg', 'IMG_002b.jpg', 'IMG_10.jpg']);
    });
  });

  group('sortPhotos', () {
    test('by name, A to Z and Z to A', () {
      final photos = [photo('c10.jpg'), photo('C2.jpg'), photo('a.jpg')];
      expect(names(sortPhotos(photos, PhotoOrder.name)), ['a.jpg', 'C2.jpg', 'c10.jpg']);
      expect(names(sortPhotos(photos, PhotoOrder.name, reverse: true)), ['c10.jpg', 'C2.jpg', 'a.jpg']);
    });

    test('by date taken, falling back to the file date', () {
      final photos = [
        photo('new.jpg', taken: DateTime(2024)),
        photo('nodate.jpg', fileDate: DateTime(2022)),
        photo('old.jpg', taken: DateTime(2001), fileDate: DateTime(2030)),
      ];
      expect(names(sortPhotos(photos, PhotoOrder.date)), ['old.jpg', 'nodate.jpg', 'new.jpg']);
      expect(names(sortPhotos(photos, PhotoOrder.date, reverse: true)), ['new.jpg', 'nodate.jpg', 'old.jpg']);
    });

    test('by date added, falling back to the file date', () {
      final photos = [
        photo('b.jpg', added: DateTime(2026, 12, 2)),
        photo('a.jpg', added: DateTime(2026, 12, 3)),
        photo('c.jpg', fileDate: DateTime(2026, 12, 1)),
      ];
      expect(names(sortPhotos(photos, PhotoOrder.added)), ['c.jpg', 'b.jpg', 'a.jpg']);
      expect(names(sortPhotos(photos, PhotoOrder.added, reverse: true)), ['a.jpg', 'b.jpg', 'c.jpg']);
    });

    test('ties are broken by path', () {
      final photos = [photo('b.jpg'), photo('a.jpg')];
      expect(names(sortPhotos(photos, PhotoOrder.date)), ['a.jpg', 'b.jpg']);
    });

    group('by place', () {
      // Melbourne CBD, St Kilda (6 km away), Sydney, London
      final photos = [
        photo('london.jpg', taken: DateTime(2019), lat: 51.507, lon: -0.128),
        photo('stkilda.jpg', taken: DateTime(2021), lat: -37.868, lon: 144.981),
        photo('nowhere.jpg', taken: DateTime(2000)),
        photo('sydney.jpg', taken: DateTime(2018), lat: -33.869, lon: 151.209),
        photo('melbourne.jpg', taken: DateTime(2020), lat: -37.814, lon: 144.963),
      ];
      const geelong = GpsCoordinates(-38.149, 144.361);

      test('groups nearby photos and puts the nearest place first', () {
        expect(names(sortPhotos(photos, PhotoOrder.location, origin: geelong)),
            ['melbourne.jpg', 'stkilda.jpg', 'sydney.jpg', 'london.jpg', 'nowhere.jpg']);
      });

      test('furthest first', () {
        expect(names(sortPhotos(photos, PhotoOrder.location, origin: geelong, reverse: true)),
            ['london.jpg', 'sydney.jpg', 'melbourne.jpg', 'stkilda.jpg', 'nowhere.jpg']);
      });

      test('without the frame location places are still grouped', () {
        final sorted = names(sortPhotos(photos, PhotoOrder.location));
        expect(sorted.last, 'nowhere.jpg');
        final m = sorted.indexOf('melbourne.jpg');
        expect(sorted[m + 1], 'stkilda.jpg');
        expect(sorted.length, 5);
      });
    });
  });

  test('distanceKm', () {
    expect(distanceKm(-37.814, 144.963, -33.869, 151.209), closeTo(714, 5));
  });

  test('normalize falls back to smart shuffle', () {
    expect(PhotoOrder.normalize('nonsense'), PhotoOrder.smartShuffle);
    expect(PhotoOrder.normalize(null), PhotoOrder.smartShuffle);
    expect(PhotoOrder.normalize('name'), PhotoOrder.name);
  });
}
