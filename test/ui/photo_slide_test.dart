import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/models/photo_entry.dart';
import 'package:open_photo_frame/ui/widgets/photo_slide.dart';

void main() {
  test('a photo replaced under the same name is not taken from the image cache', () async {
    Future<Object> key(int day) => PhotoSlide.createOptimizedProvider(
          PhotoEntry(file: File('/a.jpg'), date: DateTime(2026, 1, day), sizeBytes: 1),
          const Size(1280, 800),
        ).obtainKey(ImageConfiguration.empty);

    expect(await key(1), await key(1));
    expect(await key(1), isNot(await key(2)));
  });
}
