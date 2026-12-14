import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';
import '../widgets/drawing_background_view.dart';
import '../widgets/drawing_painter.dart';

/// Every drawing to and from the other frame, newest first (fork feature).
/// Tap one to watch it again.
class DrawingHistoryScreen extends StatefulWidget {
  const DrawingHistoryScreen({super.key, required this.service});

  final DrawingService service;

  @override
  State<DrawingHistoryScreen> createState() => _DrawingHistoryScreenState();
}

/// What became of a drawing, seen from this frame ("me" is whoever isn't [other]).
String drawingStatus(DrawingService s, Drawing d, String other) {
  final emoji = d.reactions.map((r) => r.emoji).join(' ');
  final name = s.nameOf(other);
  if (d.from == other) return emoji.isNotEmpty ? 'You sent $emoji' : (d.seenAt != null ? 'Seen' : 'Not seen yet');
  if (emoji.isNotEmpty) return '$name $emoji';
  if (d.seenAt != null) return '$name has seen it';
  if (d.shownAt != null) return 'On $name’s frame';
  return 'Sent';
}

String drawingWhen(int ms) => DateFormat('EEE d MMM, h:mm a').format(DateTime.fromMillisecondsSinceEpoch(ms));

class _DrawingHistoryScreenState extends State<DrawingHistoryScreen> {
  late Future<List<Drawing>> _list = widget.service.history();

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    const other = 'home';
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 12, 8),
            child: Row(children: [
              Expanded(
                child: Text('Drawings with ${s.nameOf(other)}',
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w600)),
              ),
              _BigButton(icon: Icons.close, label: 'Close', onTap: () => Navigator.of(context).pop()),
            ]),
          ),
          Expanded(
            child: FutureBuilder<List<Drawing>>(
              future: _list,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Couldn’t reach the server.', style: TextStyle(color: Colors.white70, fontSize: 24)),
                      const SizedBox(height: 16),
                      _BigButton(icon: Icons.refresh, label: 'Try again', onTap: () => setState(() => _list = s.history())),
                    ]),
                  );
                }
                final list = snap.data;
                if (list == null) return const Center(child: CircularProgressIndicator());
                if (list.isEmpty) {
                  return const Center(child: Text('No drawings yet.', style: TextStyle(color: Colors.white70, fontSize: 24)));
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final d = list[i];
                    return Material(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => DrawingPlayScreen(service: s, summary: d, other: other),
                        )),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          AspectRatio(aspectRatio: d.aspect, child: _Thumb(service: s, summary: d)),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                            child: Text(
                              '${d.from == other ? 'From' : 'To'} ${s.nameOf(other)}  ·  ${drawingStatus(s, d, other)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                            child: Text(drawingWhen(d.createdAt), style: const TextStyle(color: Colors.white60, fontSize: 17)),
                          ),
                        ]),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// A small, finished picture of a drawing.
class _Thumb extends StatefulWidget {
  const _Thumb({required this.service, required this.summary});
  final DrawingService service;
  final Drawing summary;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late final Future<Drawing> _full = widget.service.fetch(widget.summary.id, cached: true);

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      DrawingBackgroundView(service: widget.service, background: widget.summary.background, cacheWidth: 480),
      FutureBuilder<Drawing>(
        future: _full,
        builder: (context, snap) => snap.hasData
            ? CustomPaint(painter: StrokesPainter(snap.data!.strokes, 0))
            : const SizedBox.shrink(),
      ),
    ]);
  }
}

/// One drawing, full screen, played the way it was drawn.
class DrawingPlayScreen extends StatefulWidget {
  const DrawingPlayScreen({super.key, required this.service, required this.summary, required this.other});
  final DrawingService service;
  final Drawing summary;
  final String other;

  @override
  State<DrawingPlayScreen> createState() => _DrawingPlayScreenState();
}

class _DrawingPlayScreenState extends State<DrawingPlayScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this);
  DrawingTimeline? _timeline;
  late final Animation<double> _ms = _clock.drive(_PlayMs(() => _timeline?.total ?? 0));

  @override
  void initState() {
    super.initState();
    widget.service.fetch(widget.summary.id, cached: true).then((d) {
      if (!mounted) return;
      setState(() => _timeline = DrawingTimeline.of(d.strokes));
      _play();
    }).catchError((_) {});
  }

  void _play() {
    final tl = _timeline;
    if (tl == null) return;
    _clock.duration = Duration(milliseconds: (tl.total + 600).ceil().clamp(1, 3600000));
    _clock.forward(from: 0);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final d = widget.summary;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 12, 6),
            child: Row(children: [
              Expanded(
                child: Text(
                  '${d.from == widget.other ? 'From' : 'To'} ${s.nameOf(widget.other)}  ·  ${drawingWhen(d.createdAt)}  ·  ${drawingStatus(s, d, widget.other)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 20),
                ),
              ),
              _BigButton(icon: Icons.replay, label: 'Play again', onTap: _timeline == null ? null : _play),
              const SizedBox(width: 10),
              _BigButton(icon: Icons.close, label: 'Close', onTap: () => Navigator.of(context).pop()),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Center(
                child: AspectRatio(
                  aspectRatio: d.aspect,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(fit: StackFit.expand, children: [
                      DrawingBackgroundView(service: s, background: d.background),
                      if (_timeline != null) CustomPaint(painter: PlaybackPainter(_timeline!, _ms)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PlayMs extends Animatable<double> {
  _PlayMs(this.total);
  final num Function() total;

  @override
  double transform(double t) => -600 + t * (total() + 600);
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Material(
      color: const Color(0xDD1A1A1A),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: on ? Colors.white : Colors.white38, size: 28),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: on ? Colors.white : Colors.white38, fontSize: 22)),
          ]),
        ),
      ),
    );
  }
}
