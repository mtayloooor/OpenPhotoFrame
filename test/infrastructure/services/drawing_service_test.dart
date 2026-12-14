import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_photo_frame/domain/models/drawing.dart';
import 'package:open_photo_frame/infrastructure/services/drawing_service.dart';
import 'package:open_photo_frame/ui/widgets/photo_slide.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('drawings');
    await File('${dir.path}/drawings.json').writeAsString(jsonEncode({
      'server': 'http://mini:3040/',
      'token': 'tok',
      'photo_root': '/frame/photos',
    }));
  });

  tearDown(() => dir.delete(recursive: true));

  Map<String, dynamic> state(int rev, {List reactions = const []}) => {
        'rev': rev,
        'names': {'home': 'Michael', 'mum': 'Mum'},
        'reactions': ['❤️'],
        'inbox': [],
        'sent': [
          {'id': 'a', 'from': 'mum', 'to': 'home', 'createdAt': 1, 'reactions': reactions}
        ],
      };

  test('off without drawings.json', () async {
    await File('${dir.path}/drawings.json').delete();
    final s = DrawingService(documentsDirectory: () async => dir, client: MockClient((_) async => http.Response('', 500)));
    await s.start();
    expect(s.enabled, isFalse);
    s.dispose();
  });

  test('tells the person here when their drawing gets a reaction', () async {
    var rev = 1;
    final s = DrawingService(
      documentsDirectory: () async => dir,
      client: MockClient((req) async {
        expect(req.headers['X-Draw-Token'], 'tok');
        await Future.delayed(const Duration(milliseconds: 30));
        final body = rev == 1 ? state(1) : state(2, reactions: [{'emoji': '❤️', 'at': 2}]);
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    final notices = <String>[];
    s.notices.listen(notices.add);
    await s.start();
    expect(s.enabled, isTrue);
    await Future.delayed(const Duration(milliseconds: 100));
    rev = 2;
    await Future.delayed(const Duration(milliseconds: 150));
    expect(notices, ['Michael ❤️ your drawing']);
    s.dispose();
  });

  test('a drawing made offline waits in the outbox, then goes', () async {
    var up = false;
    final posted = <Map<String, dynamic>>[];
    final s = DrawingService(
      documentsDirectory: () async => dir,
      client: MockClient((req) async {
        await Future.delayed(const Duration(milliseconds: 20));
        if (!up) throw const SocketException('down');
        if (req.method == 'POST' && req.url.path == '/v1/drawings') {
          posted.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response('{}', 200);
        }
        return http.Response(jsonEncode(state(1)), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    await s.start();
    final went = await s.send(
      strokes: [DrawingStroke(color: const Color(0xFF111111), width: 0.005, t: 0, points: [const DrawingPoint(0.5, 0.5, 0)])],
      background: const DrawingBackground.photo('IMG_1.jpeg'),
    );
    expect(went, isFalse);
    expect(await s.pendingCount(), 1);
    up = true;
    final ok = await s.send(
      strokes: [DrawingStroke(color: const Color(0xFF111111), width: 0.005, t: 0, points: [const DrawingPoint(0.2, 0.2, 0)])],
      background: const DrawingBackground.blank(Color(0xFFFFFFFF)),
    );
    expect(ok, isTrue);
    expect(posted.length, 2);
    expect(posted.first['background'], {'type': 'photo', 'path': 'IMG_1.jpeg', 'fit': 'cover'});
    expect(await s.pendingCount(), 0);
    s.dispose();
  });

  test('photo paths inside the shared folder', () {
    final s = DrawingService(documentsDirectory: () async => dir, client: MockClient((_) async => http.Response('', 500)));
    s.photoRoot = '/frame/photos';
    expect(s.sharedPathOf(File('/frame/photos/a/IMG_1.jpeg')), 'a/IMG_1.jpeg');
    expect(s.sharedPathOf(File('/elsewhere/IMG_1.jpeg')), isNull);
    s.dispose();
  });

  test('arrivals: only drawings that arrive after the first look; history is newest first', () async {
    var calls = 0;
    final s = DrawingService(
      documentsDirectory: () async => dir,
      client: MockClient((req) async {
        await Future.delayed(const Duration(milliseconds: 20));
        if (req.url.path == '/v1/history') {
          return http.Response(jsonEncode({'drawings': [
            {'id': 'n', 'from': 'home', 'to': 'mum', 'createdAt': 2, 'reactions': []},
            {'id': 'o', 'from': 'mum', 'to': 'home', 'createdAt': 1, 'reactions': [{'emoji': '❤️', 'at': 3}]},
          ]}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }
        calls++;
        return http.Response(jsonEncode({...state(calls), 'inbox': [
          {'id': 'x', 'from': 'home', 'to': 'mum', 'createdAt': 1, 'reactions': []},
          if (calls > 1)
            {'id': 'y', 'from': 'home', 'to': 'mum', 'createdAt': 2, 'reactions': [],
             'background': {'type': 'photo', 'path': 'a.jpg', 'fit': 'contain'}},
        ]}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    final arrived = <String>[];
    s.arrivals.listen((d) => arrived.add(d.id));
    await s.start();
    await Future.delayed(const Duration(milliseconds: 120));
    expect(s.inbox.map((d) => d.id), ['x', 'y']);
    expect(arrived, ['y']);
    expect(s.inbox.last.background.contain, isTrue);
    expect(s.inbox.last.background.toJson()['fit'], 'contain');
    final h = await s.history();
    expect(h.map((d) => d.id), ['n', 'o']);
    expect(h.last.reactions.single.emoji, '❤️');
    s.dispose();
  });

  test('prefs are kept in drawings-prefs.json and switch drawings off', () async {
    final s = DrawingService(documentsDirectory: () async => dir, client: MockClient((_) async => http.Response('', 500)));
    await s.start();
    expect(s.enabled, isTrue);
    expect(s.prefs.holdMs, 2000);
    await s.setPrefs(s.prefs.copyWith(on: false, everyPhotos: 3, volume: 0.2, holdMs: 1500));
    expect(s.enabled, isFalse);
    s.dispose();
    final t = DrawingService(documentsDirectory: () async => dir, client: MockClient((_) async => http.Response('', 500)));
    await t.start();
    expect(t.configured, isTrue);
    expect(t.enabled, isFalse);
    expect(t.prefs.everyPhotos, 3);
    expect(t.prefs.volume, 0.2);
    expect(t.prefs.holdMs, 1500);
    t.dispose();
  });

  test('a photo background keeps its fit and borders', () {
    final a = DrawingBackground.fromJson({'type': 'photo', 'path': 'a.jpg', 'fit': 'contain', 'blur': false});
    expect(a.contain, isTrue);
    expect(a.blur, isFalse);
    expect(a.toJson(), {'type': 'photo', 'path': 'a.jpg', 'fit': 'contain', 'blur': false});
    final b = DrawingBackground.fromJson({'type': 'photo', 'path': 'b.jpg'}); // older drawings: cropped
    expect(b.contain, isFalse);
    expect(b.toJson()['fit'], 'cover');
  });

  test('photo layout decides whether a photo fills the drawing', () {
    const area = 1.6;
    expect(PhotoSlide.fills('fill', 0.75, area), isTrue);
    expect(PhotoSlide.fills('fit', 1.5, area), isFalse);
    expect(PhotoSlide.fills('smart', 1.5, area), isTrue); // 3:2 landscape
    expect(PhotoSlide.fills('smart', 4 / 3, area), isTrue);
    expect(PhotoSlide.fills('smart', 0.75, area), isFalse); // portrait
    expect(PhotoSlide.fills('smart', 3.0, area), isFalse); // panorama
    expect(PhotoSlide.fills('smart', null, area), isFalse);
  });
}
