import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';
import 'drawing_background_view.dart';
import 'drawing_painter.dart';

/// An unseen drawing as a slide (fork feature): full screen, only the drawing,
/// played the way it was drawn, again and again with a pause on the finished
/// drawing. A tap shows reactions, Seen, Pause and Later for a few seconds.
///
/// It loops at least [minLoops] times, and for at least [minDuration] (the
/// slide duration), then calls [onDone]; so do Later, a reaction and Seen.
/// A swipe calls [onSwipe] (true = to the next photo).
class DrawingInboxOverlay extends StatefulWidget {
  const DrawingInboxOverlay({
    super.key,
    required this.service,
    required this.item,
    required this.minDuration,
    required this.onDone,
    required this.onSwipe,
  });

  final DrawingService service;
  final Drawing item;
  final Duration minDuration;
  final VoidCallback onDone;
  final ValueChanged<bool> onSwipe;

  static const minLoops = 3;
  static const leadMs = 600; // before the first stroke
  // The pause on the finished drawing before it loops is the frame's setting (DrawingPrefs.holdMs).
  static const controlsFor = Duration(seconds: 6);

  /// How many loops a drawing [totalMs] long plays: at least [minLoops], and enough to last [minDuration].
  static int loopsFor(int totalMs, Duration minDuration, int holdMs) {
    final cycle = leadMs + totalMs + holdMs;
    return math.max(minLoops, (minDuration.inMilliseconds / cycle).ceil());
  }

  @override
  State<DrawingInboxOverlay> createState() => _DrawingInboxOverlayState();
}

class _DrawingInboxOverlayState extends State<DrawingInboxOverlay> with TickerProviderStateMixin {
  Drawing? _drawing;
  DrawingTimeline? _timeline;
  late final AnimationController _ms = AnimationController.unbounded(vsync: this, value: -1.0 * DrawingInboxOverlay.leadMs);
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  double _elapsed = 0;
  int _loops = 0;
  int _loopsNeeded = DrawingInboxOverlay.minLoops;
  bool _paused = false;
  bool _controls = false;
  Timer? _controlsTimer;
  bool _busy = false;
  bool _finished = false;
  String? _reacted;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.item.id;
    try {
      final d = await widget.service.fetch(id, cached: true);
      if (!mounted || widget.item.id != id) return;
      final tl = DrawingTimeline.of(d.strokes);
      setState(() {
        _drawing = d;
        _timeline = tl;
        _error = null;
        _loopsNeeded = DrawingInboxOverlay.loopsFor(tl.total, widget.minDuration, widget.service.prefs.holdMs);
      });
      if (widget.item.shownAt == null) widget.service.markShown(id);
      _ticker.start();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Couldn’t load the drawing. Trying again…');
      await Future.delayed(const Duration(seconds: 10));
      if (mounted && widget.item.id == id) _load();
    }
  }

  void _tick(Duration now) {
    final tl = _timeline;
    if (tl == null) return;
    final last = _last;
    _last = now;
    if (last != null && !_paused) {
      _elapsed += math.min((now - last).inMicroseconds / 1000.0, 100.0);
    }
    final cycle = (DrawingInboxOverlay.leadMs + tl.total + widget.service.prefs.holdMs).toDouble();
    final n = (_elapsed / cycle).floor();
    if (n > _loops) {
      _loops = n;
      // Done, unless the buttons are up (then at the end of a later loop).
      if (_loops >= _loopsNeeded && !_controls && !_busy) {
        _finish();
        return;
      }
    }
    final t = (_elapsed % cycle) - DrawingInboxOverlay.leadMs;
    // Past the end, hold the finished drawing without repainting every frame.
    final v = t > tl.total ? tl.total.toDouble() : t;
    if (v != _ms.value) _ms.value = v;
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    widget.onDone();
  }

  void _showControls() {
    setState(() => _controls = true);
    _controlsTimer?.cancel();
    _controlsTimer = Timer(DrawingInboxOverlay.controlsFor, () {
      if (mounted) setState(() => _controls = false);
    });
  }

  Future<void> _act(Future<void> Function() call, {String? emoji}) async {
    _showControls();
    setState(() {
      _busy = true;
      _reacted = emoji;
    });
    try {
      if (emoji != null) await Future.delayed(const Duration(milliseconds: 1200));
      await call();
      if (mounted) _finish();
    } catch (_) {
      if (mounted) setState(() => _reacted = null);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _ticker.dispose();
    _ms.dispose();
    super.dispose();
  }

  Widget _pill({required IconData icon, required String label, VoidCallback? onTap}) => Material(
        color: Colors.white24,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap == null
              ? null
              : () {
                  _showControls();
                  onTap();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final item = widget.item;
    final d = _drawing;
    final more = s.inbox.length - 1;
    const shade = Color(0x8C000000);
    return Material(
      color: Colors.black,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _showControls,
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v == 0 || _finished) return;
          _finished = true;
          _ticker.stop();
          widget.onSwipe(v < 0);
        },
        child: Stack(fit: StackFit.expand, children: [
          Center(
            child: d == null
                ? Text(_error ?? 'Loading…', style: const TextStyle(color: Colors.white54, fontSize: 22))
                : AspectRatio(
                    aspectRatio: d.aspect,
                    child: Stack(fit: StackFit.expand, children: [
                      DrawingBackgroundView(service: s, background: d.background),
                      RepaintBoundary(child: CustomPaint(painter: PlaybackPainter(_timeline!, _ms))),
                      if (_reacted != null) Center(child: Text(_reacted!, style: const TextStyle(fontSize: 160))),
                    ]),
                  ),
          ),
          IgnorePointer(
            ignoring: !_controls,
            child: AnimatedOpacity(
              opacity: _controls ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Container(
                  color: shade,
                  padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                        '${s.nameOf(item.from)} sent you a drawing${more > 0 ? '  ·  $more more' : ''}',
                        style: const TextStyle(color: Colors.white, fontSize: 24),
                      ),
                    ),
                    _pill(
                      icon: _paused ? Icons.play_arrow : Icons.pause,
                      label: _paused ? 'Play' : 'Pause',
                      onTap: d == null ? null : () => setState(() => _paused = !_paused),
                    ),
                    const SizedBox(width: 10),
                    _pill(icon: Icons.schedule, label: 'Later', onTap: _busy ? null : _finish),
                  ]),
                ),
                Container(
                  color: shade,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final e in s.reactions)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Material(
                          color: Colors.white24,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _busy || d == null ? null : () => _act(() => s.react(item.id, e), emoji: e),
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: Center(child: Text(e, style: const TextStyle(fontSize: 38))),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 20),
                    Material(
                      color: Colors.white38,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: _busy ? null : () => _act(() => s.markSeen(item.id)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 34, vertical: 20),
                          child: Text('Seen',
                              style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
