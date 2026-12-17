import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/ui/slide_durations.dart';

void main() {
  test('labels', () {
    expect(slideDurationSteps.map(slideDurationLabel).toList(), [
      'Stay on one photo', '1 min', '2 min', '5 min', '10 min', '15 min', '20 min', '30 min', '45 min',
      '1 hour', '1½ hours', '3 hours', '6 hours', '12 hours',
    ]);
  });
  test('an older value snaps to the nearest step on the slider', () {
    expect(slideDurationSteps[nearestSlideDurationStep(600)], 600);
    expect(slideDurationSteps[nearestSlideDurationStep(420)], 300); // 7 min
    expect(slideDurationSteps[nearestSlideDurationStep(30)], 0);
    expect(slideDurationLabel(420), '7 min');
  });
}
