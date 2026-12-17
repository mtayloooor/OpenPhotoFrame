/// The slide durations Settings offers (fork), in seconds. 0 means the photo stays until it's swiped.
const slideDurationSteps = <int>[
  0, 60, 120, 300, 600, 900, 1200, 1800, 2700, 3600, 5400, 10800, 21600, 43200,
];

/// The index of the step nearest to [seconds] (for a value an older version saved, e.g. 7 minutes).
int nearestSlideDurationStep(int seconds) {
  var best = 0;
  for (var i = 1; i < slideDurationSteps.length; i++) {
    if ((slideDurationSteps[i] - seconds).abs() < (slideDurationSteps[best] - seconds).abs()) best = i;
  }
  return best;
}

/// "Stay on one photo", "1 min", "45 min", "1 hour", "1½ hours", "12 hours".
String slideDurationLabel(int seconds) {
  if (seconds <= 0) return 'Stay on one photo';
  if (seconds < 3600) {
    final m = (seconds / 60).round();
    return m < 1 ? '$seconds sec' : '$m min';
  }
  final h = seconds / 3600;
  final whole = h.floor();
  final half = (h - whole - 0.5).abs() < 0.01;
  if (h == whole) return whole == 1 ? '1 hour' : '$whole hours';
  if (half) return '$whole½ hours';
  return '${h.toStringAsFixed(1)} hours';
}
