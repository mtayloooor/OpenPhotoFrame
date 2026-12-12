import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/models/overlay_line_order.dart';

void main() {
  group('OverlayLineOrder', () {
    test('defaults when nothing is saved', () {
      expect(OverlayLineOrder.normalise(null), ['caption', 'date', 'place']);
    });

    test('keeps a saved order', () {
      expect(OverlayLineOrder.normalise(['date', 'place', 'caption']), ['date', 'place', 'caption']);
    });

    test('drops unknown and repeated lines, adds missing ones', () {
      expect(OverlayLineOrder.normalise(['place', 'x', 'place', 'caption']), ['place', 'caption', 'date']);
    });

    test('moving down skips hidden lines', () {
      final order = OverlayLineOrder.move(['caption', 'date', 'place'], 'caption',
          up: false, visible: {'caption', 'place'});
      expect(order, ['date', 'place', 'caption']);
    });

    test('moving past the end changes nothing', () {
      expect(OverlayLineOrder.move(['caption', 'date', 'place'], 'place', up: false, visible: {'caption', 'date', 'place'}),
          ['caption', 'date', 'place']);
    });

    test('moving up', () {
      expect(OverlayLineOrder.move(['caption', 'date', 'place'], 'date', up: true, visible: {'caption', 'date', 'place'}),
          ['date', 'caption', 'place']);
    });
  });
}
