import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';
import 'drawing_background_view.dart';
import 'drawing_painter.dart';

/// A drawing that has arrived, full screen, played back the way it was drawn
/// (fork feature). Reacting or tapping "Seen" moves on to the next one; until
/// then it stays over the photos and plays again every two minutes. "Later"
/// hides it for [DrawingService.laterFor], then it's back.
class DrawingInboxOverlay extends StatefulWidget {
  const DrawingInboxOverlay({super.key, required this.service, required this.item});

  final DrawingService service;
  final Drawing item;

  @override
  State<DrawingInboxOverlay> createState() => _DrawingInboxOverlayState();
}

class _DrawingInboxOverlayState extends State<DrawingInboxOverlay> with SingleTickerProviderStateMixin {
  Drawing? _drawing;
  DrawingTimeline? _timeline;
  late final AnimationController _clock = AnimationController(vsync: this);
  bool _busy = false;
  String? _reacted;
  String? _error;
  static const replayEvery = Duration(minutes: 2);
  Timer? _replay;

  @override
  void initState() {
    super.initState();
    _load();
    _replay = Timer.periodic(replayEvery, (_) {
      if (mounted && !_busy) _play();
    });
  }

  @override
  void didUpdateWidget(DrawingInboxOverlay old) {
    super.didUpdateWidget(old);
    if (old.item.id != widget.item.id) {
      _drawing = null;
      _timeline = null;
      _reacted = null;
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.item.id;
    try {
      final d = await widget.service.fetch(id);
      if (!mounted || widget.item.id != id) return;
      final tl = DrawingTimeline.of(d.strokes);
      setState(() {
        _drawing = d;
        _timeline = tl;
        _error = null;
      });
      if (d.shownAt == null) widget.service.markShown(id);
      _play();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Couldn’t load the drawing. Trying again…');
      await Future.delayed(const Duration(seconds: 10));
      if (mounted && widget.item.id == id) _load();
    }
  }

  void _play() {
    final tl = _timeline;
    if (tl == null) return;
    // The controller's value runs in ms: a short pause, then the strokes at their own pace.
    const lead = 600.0;
    _clock.duration = Duration(milliseconds: (tl.total + lead).ceil().clamp(1, 3600000));
    _clock.value = 0;
    _clock.forward();
  }

  // ms into playback from the controller's 0..1 value.
  late final Animation<double> _ms = _clock.drive(_MsTween(this));

  Future<void> _act(Future<void> Function() call, {String? emoji}) async {
    setState(() {
      _busy = true;
      _reacted = emoji;
    });
    try {
      if (emoji != null) await Future.delayed(const Duration(milliseconds: 1200));
      await call();
    } catch (_) {
      if (mounted) setState(() => _reacted = null);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _replay?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final item = widget.item;
    final d = _drawing;
    final more = s.inbox.length - 1;
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
            child: Row(children: [
              Expanded(
                child: Text(
                  '${s.nameOf(item.from)} sent you a drawing${more > 0 ? '  ·  $more more' : ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 22),
                ),
              ),
              TextButton.icon(
                onPressed: d == null ? null : _play,
                icon: const Icon(Icons.replay, color: Colors.white70, size: 28),
                label: const Text('Play again', style: TextStyle(color: Colors.white70, fontSize: 20)),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: _busy ? null : () => s.later(item.id),
                icon: const Icon(Icons.schedule, color: Colors.white70, size: 28),
                label: const Text('Later', style: TextStyle(color: Colors.white70, fontSize: 20)),
              ),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: d == null
                    ? Text(_error ?? 'Loading…', style: const TextStyle(color: Colors.white54, fontSize: 22))
                    : AspectRatio(
                        aspectRatio: d.aspect,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(fit: StackFit.expand, children: [
                            DrawingBackgroundView(service: s, background: d.background),
                            CustomPaint(painter: PlaybackPainter(_timeline!, _ms)),
                            if (_reacted != null)
                              Center(child: Text(_reacted!, style: const TextStyle(fontSize: 160))),
                          ]),
                        ),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final e in s.reactions)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Material(
                    color: Colors.white12,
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
                color: Colors.white24,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: _busy ? null : () => _act(() => s.markSeen(item.id)),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 34, vertical: 20),
                    child: Text('Seen', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Maps the controller's 0..1 to ms into playback (starting slightly negative, for a pause first).
class _MsTween extends Animatable<double> {
  _MsTween(this.state);
  final _DrawingInboxOverlayState state;

  @override
  double transform(double t) {
    final total = state._timeline?.total ?? 0;
    return -600 + t * (total + 600);
  }
}
