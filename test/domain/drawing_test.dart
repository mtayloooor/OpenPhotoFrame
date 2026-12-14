import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/models/drawing.dart';

DrawingStroke stroke(int t, int length) => DrawingStroke(
      color: const Color(0xFFE53935),
      width: 0.005,
      t: t,
      points: [const DrawingPoint(0.1, 0.1, 0), DrawingPoint(0.5, 0.5, length)],
    );

void main() {
  test('timeline keeps short pauses and shortens long ones', () {
    // 0-300, then a 200 ms pause (kept), then 5 s pause (cut to 600)
    final tl = DrawingTimeline.of([stroke(0, 300), stroke(500, 100), stroke(5600, 100)]);
    expect(tl.items.map((i) => i.at).toList(), [0, 500, 1200]);
    expect(tl.total, 1300);
  });

  test('strokes drawn at the same time still overlap', () {
    final tl = DrawingTimeline.of([stroke(0, 1000), stroke(200, 300)]);
    expect(tl.items.map((i) => i.at).toList(), [0, 200]);
    expect(tl.total, 1000);
  });

  test('json round trip matches the server format', () {
    final j = {
      'id': 'x',
      'from': 'home',
      'to': 'mum',
      'createdAt': 5,
      'aspect': 1.6,
      'background': {'type': 'photo', 'path': 'IMG_1.jpeg'},
      'strokes': [
        {'c': '#e53935', 'w': 0.01, 't': 0, 'p': [[0.12345, 0.5, 0], [0.9, 0.2, 400]]}
      ],
      'reactions': [{'emoji': '❤️', 'at': 9}],
    };
    final d = Drawing.fromJson(j);
    expect(d.background.isPhoto, isTrue);
    expect(d.background.path, 'IMG_1.jpeg');
    expect(d.reactions.single.emoji, '❤️');
    final back = d.strokes.single.toJson();
    expect(back['c'], '#e53935');
    expect(back['p'], [[0.1235, 0.5, 0], [0.9, 0.2, 400]]);
    expect(const DrawingBackground.blank(Color(0xFFFFFFFF)).toJson(), {'type': 'blank', 'color': '#ffffff'});
  });
}
