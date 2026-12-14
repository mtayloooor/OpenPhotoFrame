import 'package:flutter/widgets.dart';

import '../../domain/models/drawing.dart';

/// Paints one stroke, up to [upToMs] into it (all of it by default). Same curve
/// smoothing as the dashboard's web page, so both sides look alike.
void paintDrawingStroke(Canvas canvas, Size size, DrawingStroke k, {int? upToMs}) {
  final pts = k.points;
  var n = 0;
  while (n < pts.length && (upToMs == null || pts[n].ms <= upToMs)) {
    n++;
  }
  if (n == 0) return;
  final lw = (k.width * size.width).clamp(1.0, 200.0);
  double x(int i) => pts[i].x * size.width;
  double y(int i) => pts[i].y * size.height;
  if (n == 1) {
    canvas.drawCircle(Offset(x(0), y(0)), lw / 2, Paint()..color = k.color);
    return;
  }
  final path = Path()..moveTo(x(0), y(0));
  for (var i = 1; i < n - 1; i++) {
    path.quadraticBezierTo(x(i), y(i), (x(i) + x(i + 1)) / 2, (y(i) + y(i + 1)) / 2);
  }
  path.lineTo(x(n - 1), y(n - 1));
  canvas.drawPath(
    path,
    Paint()
      ..color = k.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true,
  );
}

/// Paints finished strokes (all of each).
class StrokesPainter extends CustomPainter {
  final List<DrawingStroke> strokes;
  final int version; // bump to repaint when the list changes in place
  StrokesPainter(this.strokes, this.version);

  @override
  void paint(Canvas canvas, Size size) {
    for (final k in strokes) {
      paintDrawingStroke(canvas, size, k);
    }
  }

  @override
  bool shouldRepaint(StrokesPainter old) => old.version != version || old.strokes != strokes;
}

/// Paints a drawing as it stands [timeMs] into playback.
class PlaybackPainter extends CustomPainter {
  final DrawingTimeline timeline;
  final Animation<double> clock; // value = ms into playback
  PlaybackPainter(this.timeline, this.clock) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    for (final item in timeline.items) {
      if (t < item.at) break;
      paintDrawingStroke(canvas, size, item.stroke, upToMs: (t - item.at).floor());
    }
  }

  @override
  bool shouldRepaint(PlaybackPainter old) => old.timeline != timeline;
}
