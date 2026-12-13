// Whiteboard touch test for the photo frame.
//
// A throwaway app to see whether the frame's touch screen and GPU are quick
// enough for a shared "portal" whiteboard. Raw pointer events (Listener, no
// gesture recogniser, so no touch slop delay), one finger per stroke with
// multi-touch, finished strokes baked into a single Picture so only the live
// strokes are redrawn. The HUD shows frames per second, touch events per
// second, fingers down, and the worst frame time in the last second.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: WhiteboardPage(),
  ));
}

class Stroke {
  Stroke(this.color, this.width);
  final Color color;
  final double width;
  final List<Offset> points = [];

  void paint(Canvas canvas) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    if (points.length == 1) {
      canvas.drawCircle(points.first, width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    // Smooth with quadratic curves through the midpoints.
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final p = points[i];
      final n = points[i + 1];
      path.quadraticBezierTo(p.dx, p.dy, (p.dx + n.dx) / 2, (p.dy + n.dy) / 2);
    }
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, paint);
  }
}

class Board extends ChangeNotifier {
  final List<Stroke> done = [];
  final Map<int, Stroke> live = {};
  ui.Picture? baked;

  void start(int id, Offset p, Color c, double w) {
    live[id] = Stroke(c, w)..points.add(p);
    notifyListeners();
  }

  void move(int id, Offset p) {
    final s = live[id];
    if (s == null) return;
    if ((s.points.last - p).distanceSquared < 1) return;
    s.points.add(p);
    notifyListeners();
  }

  void end(int id) {
    final s = live.remove(id);
    if (s == null) return;
    done.add(s);
    _bakeAdd(s);
    notifyListeners();
  }

  void _bakeAdd(Stroke s) {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    if (baked != null) canvas.drawPicture(baked!);
    s.paint(canvas);
    baked = rec.endRecording();
  }

  void _rebake() {
    baked = null;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    for (final s in done) {
      s.paint(canvas);
    }
    baked = rec.endRecording();
  }

  void undo() {
    if (done.isEmpty) return;
    done.removeLast();
    _rebake();
    notifyListeners();
  }

  void clear() {
    done.clear();
    live.clear();
    baked = null;
    notifyListeners();
  }
}

class BoardPainter extends CustomPainter {
  BoardPainter(this.board) : super(repaint: board);
  final Board board;

  @override
  void paint(Canvas canvas, Size size) {
    if (board.baked != null) canvas.drawPicture(board.baked!);
    for (final s in board.live.values) {
      s.paint(canvas);
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter old) => false;
}

class WhiteboardPage extends StatefulWidget {
  const WhiteboardPage({super.key});
  @override
  State<WhiteboardPage> createState() => _WhiteboardPageState();
}

enum Bg { white, black, photo }

class _WhiteboardPageState extends State<WhiteboardPage> {
  final board = Board();
  static const colors = [
    Colors.black,
    Colors.white,
    Color(0xFFE53935),
    Color(0xFFFB8C00),
    Color(0xFFFDD835),
    Color(0xFF43A047),
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
  ];
  static const widths = [3.0, 6.0, 12.0, 24.0];
  Color color = Colors.black;
  double width = 6.0;
  Bg bg = Bg.white;
  bool hud = true;

  // Stats.
  int _frames = 0, _events = 0;
  double _worstMs = 0;
  int fps = 0, eps = 0;
  double worstMs = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        fps = _frames;
        eps = _events;
        worstMs = _worstMs;
        _frames = 0;
        _events = 0;
        _worstMs = 0;
      });
    });
  }

  void _onTimings(List<FrameTiming> timings) {
    _frames += timings.length;
    for (final t in timings) {
      final ms = t.totalSpan.inMicroseconds / 1000.0;
      if (ms > _worstMs) _worstMs = ms;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  Widget _background() {
    switch (bg) {
      case Bg.white:
        return const ColoredBox(color: Colors.white);
      case Bg.black:
        return const ColoredBox(color: Colors.black);
      case Bg.photo:
        // A stand-in for a photo behind the drawing (the "overlay" idea).
        return const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF355C7D), Color(0xFF6C5B7B), Color(0xFFC06C84), Color(0xFFF8B195)],
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          _background(),
          Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              _events++;
              board.start(e.pointer, e.localPosition, color, width);
            },
            onPointerMove: (e) {
              _events++;
              board.move(e.pointer, e.localPosition);
            },
            onPointerUp: (e) {
              _events++;
              board.end(e.pointer);
            },
            onPointerCancel: (e) => board.end(e.pointer),
            child: RepaintBoundary(
              child: CustomPaint(painter: BoardPainter(board), size: Size.infinite),
            ),
          ),
          Positioned(left: 8, right: 8, bottom: 8, child: _toolbar()),
          if (hud) Positioned(left: 8, top: 8, child: _hud()),
        ],
      ),
    );
  }

  Widget _hud() {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
        child: Text(
          '$fps fps   $eps touch events/s   '
          'worst frame ${worstMs.toStringAsFixed(0)} ms   '
          'fingers ${board.live.length}   strokes ${board.done.length}',
          style: const TextStyle(color: Colors.white, fontSize: 14, fontFeatures: [ui.FontFeature.tabularFigures()]),
        ),
      ),
    );
  }

  Widget _toolbar() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade900.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in colors)
              GestureDetector(
                onTap: () => setState(() => color = c),
                child: Container(
                  margin: const EdgeInsets.all(5),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c == color ? Colors.lightBlueAccent : Colors.white24,
                      width: c == color ? 4 : 1.5,
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            for (final w in widths)
              GestureDetector(
                onTap: () => setState(() => width = w),
                child: Container(
                  margin: const EdgeInsets.all(4),
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: w == width ? Colors.white24 : Colors.transparent,
                  ),
                  child: Container(
                    width: w.clamp(3, 26),
                    height: w.clamp(3, 26),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            _btn(Icons.undo, 'Undo', board.undo),
            _btn(Icons.delete_outline, 'Clear', board.clear),
            _btn(
              bg == Bg.white ? Icons.wb_sunny_outlined : bg == Bg.black ? Icons.dark_mode_outlined : Icons.image_outlined,
              'Background',
              () => setState(() => bg = Bg.values[(bg.index + 1) % Bg.values.length]),
            ),
            _btn(Icons.speed, 'Stats', () => setState(() => hud = !hud)),
            _btn(Icons.close, 'Exit', () => SystemNavigator.pop()),
          ],
        ),
      ),
    );
  }

  Widget _btn(IconData icon, String tip, VoidCallback onTap) {
    return IconButton(
      onPressed: () {
        onTap();
        setState(() {});
      },
      tooltip: tip,
      iconSize: 28,
      color: Colors.white,
      icon: Icon(icon),
    );
  }
}
