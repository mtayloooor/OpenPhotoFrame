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

  group('smart shuffle', () {
    setUp(() => settings = const PhotoOrderSettings(order: PhotoOrder.smartShuffle));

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

  group('smart shuffle, newer and older photos', () {
    setUp(() => settings = const PhotoOrderSettings(order: PhotoOrder.smartShuffle));

    test('a new photo tends to come early in the round', () {
      var early = 0;
      for (var run = 0; run < 200; run++) {
        final s = PhotoOrderStrategy(settings: () => settings);
        final photos = [
          for (var i = 0; i < 9; i++) photo('p$i.jpg'),
          PhotoEntry(file: File('/photos/new.jpg'), date: DateTime.now(), sizeBytes: 1),
        ];
        final shown = [for (var i = 0; i < 10; i++) name(s.nextPhoto(photos))];
        expect(shown.toSet().length, 10);
        if (shown.indexOf('new.jpg') < 3) early++;
      }
      expect(early, greaterThan(150)); // about 198 of 200; 60 if it didn't count
    });

    test('the last photos of a round are not the first of the next', () {
      final photos = [for (var i = 0; i < 9; i++) photo('p$i.jpg')];
      var last = <String>{};
      for (var round = 0; round < 20; round++) {
        final shown = [for (var i = 0; i < 9; i++) name(strategy.nextPhoto(photos))];
        expect(last.contains(shown.first), isFalse, reason: 'round $round');
        last = shown.sublist(6).toSet();
      }
    });

    test('finishes its round after a restart', () async {
      final store = MemoryStore();
      var now = DateTime(2026);
      PhotoOrderStrategy make() =>
          PhotoOrderStrategy(settings: () => settings, store: store, now: () => now);
      final photos = [for (var i = 0; i < 7; i++) photo('p$i.jpg')];
      final first = make();
      await first.restoreState();
      final shown = <String>[];
      for (var i = 0; i < 4; i++) {
        shown.add(name(first.nextPhoto(photos)));
        now = now.add(PhotoOrderStrategy.saveInterval);
      }
      final second = make();
      await second.restoreState();
      for (var i = 0; i < 3; i++) {
        shown.add(name(second.nextPhoto(photos)));
      }
      expect(shown.toSet().length, 7);
    });

    test('one or two photos keep going', () {
      final one = [photo('a.jpg')];
      expect([for (var i = 0; i < 3; i++) name(strategy.nextPhoto(one))], ['a.jpg', 'a.jpg', 'a.jpg']);
      final two = [photo('a.jpg'), photo('b.jpg')];
      expect({name(strategy.nextPhoto(two)), name(strategy.nextPhoto(two))}, {'a.jpg', 'b.jpg'});
    });
  });

  test('shuffle is plain random, but never the same photo twice in a row', () {
    settings = const PhotoOrderSettings(order: PhotoOrder.shuffle);
    final photos = [for (var i = 0; i < 7; i++) photo('p$i.jpg')];
    final shown = [for (var i = 0; i < 700; i++) name(strategy.nextPhoto(photos))];
    for (var i = 1; i < shown.length; i++) {
      expect(shown[i], isNot(shown[i - 1]));
    }
    expect(shown.toSet().length, 7);
    final rounds = [for (var i = 0; i < 700; i += 7) shown.sublist(i, i + 7).toSet().length];
    expect(rounds.where((n) => n < 7), isNotEmpty);
    expect(name(strategy.nextPhoto([photo('only.jpg')])), 'only.jpg');
    expect(name(strategy.nextPhoto([photo('only.jpg')])), 'only.jpg');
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
