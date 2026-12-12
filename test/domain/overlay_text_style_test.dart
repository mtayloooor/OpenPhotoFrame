import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/models/overlay_text_style.dart';

void main() {
  test('round-trips through its stored map', () {
    const style = OverlayTextStyle(size: 'xlarge', bold: true, underline: true);
    expect(OverlayTextStyle.fromMap(style.toMap()), style);
  });

  test('falls back to the old single size when nothing is stored', () {
    final style = OverlayTextStyle.fromMap(null, fallbackSize: 'large');
    expect(style.size, 'large');
    expect(style.bold || style.italic || style.underline, isFalse);
  });

  test('ignores an unknown size', () {
    expect(OverlayTextStyle.fromMap({'size': 'huge'}).size, 'small');
  });

  test('sizes grow from smallest to largest', () {
    final sizes = OverlayTextStyle.sizes
        .map((s) => OverlayTextStyle(size: s).fontSize)
        .toList();
    expect(sizes, [...sizes]..sort());
  });
}
