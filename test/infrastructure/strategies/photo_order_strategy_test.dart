import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/interfaces/playlist_strategy.dart';
import 'package:open_photo_frame/domain/models/photo_entry.dart';
import 'package:open_photo_frame/domain/photo_order.dart';
import 'package:open_photo_frame/infrastructure/strategies/photo_order_strategy.dart';

PhotoEntry photo(String name) => PhotoEntry(
      file: File('/photos/$name'),
      date: DateTime(2020),
      sizeBytes: 1,
    );

String name(PhotoEntry? p) => p!.file.path.split('/').last;

class MemoryStore implements PlaylistStateStore {
  Map<String, dynamic>? state;
  int saves = 0;

  @override
  Future<Map<String, dynamic>?> load() async => state;

  @override
  Future<void> save(Map<String, dynamic> s) async {
    state = Map.of(s);
    saves++;
  }
}

void main() {
  var settings = const PhotoOrderSettings(order: PhotoOrder.name);
  late PhotoOrderStrategy strategy;

  setUp(() {
    settings = const PhotoOrderSettings(order: PhotoOrder.name);
    strategy = PhotoOrderStrategy(settings: () => settings, random: Random(1));
  });

  group('in sequence', () {
    test('goes through the sorted photos and starts again', () {
      final photos = [photo('c.jpg'), photo('a.jpg'), photo('b.jpg')];
      final shown = [for (var i = 0; i < 4; i++) name(strategy.nextPhoto(photos))];
      expect(shown, ['a.jpg', 'b.jpg', 'c.jpg', 'a.jpg']);
    });

    test('a new photo falls into place', () {
      final photos = [photo('a.jpg'), photo('c.jpg')];
      expect(name(strategy.nextPhoto(photos)), 'a.jpg');
      photos.add(photo('b.jpg'));
      expect(name(strategy.nextPhoto(photos)), 'b.jpg');
      expect(name(strategy.nextPhoto(photos)), 'c.jpg');
    });

    test('carries on after a deleted photo', () {
      final photos = [photo('a.jpg'), photo('b.jpg'), photo('c.jpg'), photo('d.jpg')];
      strategy.nextPhoto(photos); // a
      strategy.nextPhoto(photos); // b
      photos.removeWhere((p) => name(p) == 'b.jpg');
      expect(name(strategy.nextPhoto(photos)), 'c.jpg');
    });

    test('changing the order starts from the top', () {
      final photos = [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')];
      strategy.nextPhoto(photos); // a
      settings = const PhotoOrderSettings(order: PhotoOrder.name, reverse: true);
      expect(name(strategy.nextPhoto(photos)), 'c.jpg');
      expect(name(strategy.nextPhoto(photos)), 'b.jpg');
    });
  });

  group('shuffle', () {
    setUp(() => settings = const PhotoOrderSettings(order: PhotoOrder.shuffle));

    test('shows every photo once before any repeats', () {
      final photos = [for (var i = 0; i < 20; i++) photo('p$i.jpg')];
      String? last;
      for (var round = 0; round < 5; round++) {
        final shown = [for (var i = 0; i < 20; i++) name(strategy.nextPhoto(photos))];
        expect(shown.toSet().length, 20, reason: 'round $round');
        expect(shown.first, isNot(last), reason: 'no repeat across rounds');
        last = shown.last;
      }
    });

    test('a photo added mid-round is shown in that round', () {
      final photos = [for (var i = 0; i < 10; i++) photo('p$i.jpg')];
      final shown = <String>[];
      for (var i = 0; i < 5; i++) {
        shown.add(name(strategy.nextPhoto(photos)));
      }
      photos.add(photo('new.jpg'));
      for (var i = 0; i < 6; i++) {
        shown.add(name(strategy.nextPhoto(photos)));
      }
      expect(shown.toSet().length, 11);
      expect(shown, contains('new.jpg'));
    });

    test('a deleted photo is skipped', () {
      final photos = [for (var i = 0; i < 6; i++) photo('p$i.jpg')];
      final first = name(strategy.nextPhoto(photos));
      photos.removeWhere((p) => name(p) != first && name(p) == 'p3.jpg');
      final rest = [for (var i = 0; i < photos.length - 1; i++) name(strategy.nextPhoto(photos))];
      expect(rest, isNot(contains('p3.jpg')));
      expect({first, ...rest}.length, photos.length);
    });
  });

  test('keeps its place across a restart', () async {
    final store = MemoryStore();
    final photos = [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')];
    final first = PhotoOrderStrategy(settings: () => settings, store: store);
    await first.restoreState();
    first.nextPhoto(photos); // a (saved: order changed)
    await Future<void>.delayed(Duration.zero);
    expect(store.state?['last'], '/photos/a.jpg');

    final second = PhotoOrderStrategy(settings: () => settings, store: store);
    await second.restoreState();
    expect(name(second.nextPhoto(photos)), 'b.jpg');
  });

  test('asks for metadata for the date order only', () {
    var asked = 0;
    final s = PhotoOrderStrategy(
      settings: () => settings,
      onNeedsMetadata: () => asked++,
    );
    final photos = [photo('a.jpg')];
    s.nextPhoto(photos);
    expect(asked, 0);
    settings = const PhotoOrderSettings(order: PhotoOrder.date);
    s.nextPhoto(photos);
    expect(asked, 1);
  });
}
