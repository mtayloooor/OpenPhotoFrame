import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';
import '../widgets/drawing_background_view.dart';
import '../widgets/drawing_painter.dart';
import '../widgets/photo_slide.dart';
import 'drawing_history_screen.dart';

const _penColors = <Color>[
  Color(0xFF111111), Color(0xFFFFFFFF), Color(0xFFE53935), Color(0xFFFB8C00),
  Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA),
];
const _penWidths = <double>[3, 6, 12, 24]; // px on a 1280-wide area
// Background colours for a blank page (same list as the dashboard's DrawPage.jsx).
const _blankColors = <Color>[
  Color(0xFFFFFFFF), Color(0xFFFDF6E3), Color(0xFFFFF3B0), Color(0xFFFDE2E4), Color(0xFFDBEAFE), Color(0xFFDCFCE7),
  Color(0xFFEDE9FE), Color(0xFFD4D4D4), Color(0xFF2B2B2B), Color(0xFF111111), Color(0xFF1E3A5F), Color(0xFF1F3D2B),
];
bool _isDark(Color c) => c.computeLuminance() < 0.2;

/// Draw something to send to the other frame (fork feature). Starts over [photo]
/// (the photo on screen when it was opened) if it's one the server has too; the
/// "Background" button picks a colour for a blank page, or the photo again.
/// The photo sits the way the slideshow shows it ([photoFit], [blurBorders]),
/// and the drawing is sent that way.
class DrawScreen extends StatefulWidget {
  const DrawScreen({super.key, required this.service, this.photo, this.photoFit = 'fit', this.blurBorders = true});

  final DrawingService service;
  final File? photo;
  final String photoFit;
  final bool blurBorders;

  @override
  State<DrawScreen> createState() => _DrawScreenState();
}

class _LiveStroke {
  _LiveStroke(this.color, this.width, this.t, this.start);
  final Color color;
  final double width;
  final int t;
  final Duration start;
  final List<DrawingPoint> points = [];

  DrawingStroke toStroke() => DrawingStroke(color: color, width: width, t: t, points: points);
}

class _DrawScreenState extends State<DrawScreen> {
  final List<DrawingStroke> _done = [];
  int _version = 0;
  final Map<int, _LiveStroke> _live = {};
  final ValueNotifier<int> _liveTick = ValueNotifier(0);
  Duration? _t0; // when the first stroke began
  Size _box = Size.zero;

  late Color _color;
  double _width = 6;
  late bool _onPhoto;
  Color _blank = const Color(0xFFFFFFFF);
  String? _photoPath; // the photo's path in the shared folder
  bool _sending = false;
  String? _message;
  ImageProvider? _photoImage;
  ImageStream? _photoStream;
  ImageStreamListener? _photoListener;
  double? _photoAspect; // width / height, once decoded

  /// Whole photo (true) or cropped to fill, as the slideshow would show it.
  bool get _contain => !PhotoSlide.fills(widget.photoFit, _photoAspect, drawingAspect);

  @override
  void initState() {
    super.initState();
    final p = widget.photo;
    _photoPath = p == null ? null : widget.service.sharedPathOf(p);
    _onPhoto = _photoPath != null;
    _color = _onPhoto ? const Color(0xFFE53935) : const Color(0xFF111111);
    if (p != null) {
      _photoImage = ResizeImage(FileImage(p), width: 1280, height: 1280, policy: ResizeImagePolicy.fit);
      _photoStream = _photoImage!.resolve(ImageConfiguration.empty);
      _photoListener = ImageStreamListener((info, _) {
        final a = info.image.width / info.image.height;
        if (mounted && a != _photoAspect) setState(() => _photoAspect = a);
      }, onError: (_, _) {});
      _photoStream!.addListener(_photoListener!);
    }
  }

  @override
  void dispose() {
    if (_photoStream != null && _photoListener != null) _photoStream!.removeListener(_photoListener!);
    _liveTick.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent e) {
    if (_sending) return;
    _t0 ??= e.timeStamp;
    final k = _LiveStroke(_color, _width / 1280, (e.timeStamp - _t0!).inMilliseconds, e.timeStamp);
    k.points.add(DrawingPoint(e.localPosition.dx / _box.width, e.localPosition.dy / _box.height, 0));
    _live[e.pointer] = k;
    _liveTick.value++;
  }

  void _move(PointerMoveEvent e) {
    final k = _live[e.pointer];
    if (k == null) return;
    final x = e.localPosition.dx / _box.width, y = e.localPosition.dy / _box.height;
    final last = k.points.last;
    final dx = (x - last.x) * _box.width, dy = (y - last.y) * _box.height;
    if (dx * dx + dy * dy < 1) return;
    k.points.add(DrawingPoint(x, y, (e.timeStamp - k.start).inMilliseconds));
    _liveTick.value++;
  }

  void _up(PointerEvent e) {
    final k = _live.remove(e.pointer);
    if (k == null) return;
    setState(() {
      _done.add(k.toStroke());
      _version++;
    });
    _liveTick.value++;
  }

  void _undo() => setState(() {
        if (_done.isNotEmpty) _done.removeLast();
        if (_done.isEmpty) _t0 = null;
        _version++;
      });

  void _clear() => setState(() {
        _done.clear();
        _t0 = null;
        _version++;
      });

  Future<void> _send() async {
    if (_done.isEmpty || _sending) return;
    final other = widget.service.nameOf('home');
    setState(() => _sending = true);
    final background = _onPhoto && _photoPath != null
        ? DrawingBackground.photo(_photoPath!, contain: _contain, blur: widget.blurBorders)
        : DrawingBackground.blank(_blank);
    final went = await widget.service.send(strokes: List.of(_done), background: background);
    if (!mounted) return;
    setState(() => _message = went
        ? 'Sent to $other'
        : 'Saved. It will go to $other when the frame is back online.');
    await Future.delayed(Duration(milliseconds: went ? 1800 : 3500));
    if (mounted) Navigator.of(context).pop();
  }

  void _useBlank(Color c) => setState(() {
        _onPhoto = false;
        _blank = c;
        if (_isDark(c) && _isDark(_color)) _color = const Color(0xFFFFFFFF);
        if (!_isDark(c) && (_color == const Color(0xFFFFFFFF) || _color == c)) _color = const Color(0xFF111111);
      });

  Future<void> _pickBackground() async {
    final photo = widget.photo;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Background', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Wrap(spacing: 14, runSpacing: 14, children: [
            if (_photoPath != null && photo != null)
              GestureDetector(
                onTap: () {
                  setState(() => _onPhoto = true);
                  Navigator.of(sheet).pop();
                },
                child: Container(
                  width: 112,
                  height: 70,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _onPhoto ? const Color(0xFF7DD3FC) : Colors.white24, width: _onPhoto ? 5 : 1.5),
                    image: DecorationImage(image: ResizeImage(FileImage(photo), width: 240), fit: BoxFit.cover),
                  ),
                ),
              ),
            for (final c in _blankColors)
              GestureDetector(
                onTap: () {
                  _useBlank(c);
                  Navigator.of(sheet).pop();
                },
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: !_onPhoto && c == _blank ? const Color(0xFF7DD3FC) : Colors.white24,
                      width: !_onPhoto && c == _blank ? 5 : 1.5,
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final other = widget.service.nameOf('home');
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / c.maxHeight > drawingAspect ? c.maxHeight * drawingAspect : c.maxWidth;
        _box = Size(w, w / drawingAspect);
        final photo = widget.photo;
        return Stack(children: [
          Center(
            child: SizedBox(
              width: _box.width,
              height: _box.height,
              child: Stack(fit: StackFit.expand, children: [
                if (_onPhoto && photo != null)
                  DrawingPhoto(
                    image: _photoImage!,
                    contain: _contain,
                    blur: widget.blurBorders,
                  )
                else
                  ColoredBox(color: _blank),
                RepaintBoundary(child: CustomPaint(painter: StrokesPainter(_done, _version))),
                RepaintBoundary(
                  child: CustomPaint(painter: _LivePainter(_live, _liveTick)),
                ),
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                ),
              ]),
            ),
          ),
          // Top: close, background, send
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: Row(children: [
              _Pill(icon: Icons.close, label: 'Close', onTap: () => Navigator.of(context).pop()),
              const SizedBox(width: 10),
              _Pill(icon: Icons.palette_outlined, label: 'Background', onTap: _pickBackground),
              const SizedBox(width: 10),
              _Pill(
                icon: Icons.history,
                label: 'History',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => DrawingHistoryScreen(service: widget.service)),
                ),
              ),
              const Spacer(),
              _Pill(
                icon: Icons.send,
                label: 'Send to $other',
                primary: true,
                onTap: _done.isEmpty || _sending ? null : _send,
              ),
            ]),
          ),
          // Bottom: pens
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xDD1A1A1A), borderRadius: BorderRadius.circular(40)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final col in _penColors)
                    GestureDetector(
                      onTap: () => setState(() => _color = col),
                      child: Container(
                        margin: const EdgeInsets.all(5),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: col,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: col == _color ? const Color(0xFF7DD3FC) : Colors.white24,
                            width: col == _color ? 5 : 1.5,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  for (final pw in _penWidths)
                    GestureDetector(
                      onTap: () => setState(() => _width = pw),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: pw == _width ? Colors.white24 : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: pw.clamp(4.0, 28.0),
                          height: pw.clamp(4.0, 28.0),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  IconButton(
                    iconSize: 32,
                    color: Colors.white,
                    tooltip: 'Undo',
                    onPressed: _done.isEmpty ? null : _undo,
                    icon: const Icon(Icons.undo),
                  ),
                  IconButton(
                    iconSize: 32,
                    color: Colors.white,
                    tooltip: 'Start again',
                    onPressed: _done.isEmpty ? null : _clear,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ]),
              ),
            ),
          ),
          if (_message != null)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
                    decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(24)),
                    child: Text(_message!, style: const TextStyle(color: Colors.white, fontSize: 30)),
                  ),
                ),
              ),
            )
          else if (_sending)
            const Positioned.fill(child: Center(child: CircularProgressIndicator())),
        ]);
      }),
    );
  }
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.live, ValueNotifier<int> tick) : super(repaint: tick);
  final Map<int, _LiveStroke> live;

  @override
  void paint(Canvas canvas, Size size) {
    for (final k in live.values) {
      paintDrawingStroke(canvas, size, k.toStroke());
    }
  }

  @override
  bool shouldRepaint(_LivePainter old) => false;
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, this.onTap, this.primary = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: primary ? (enabled ? const Color(0xFF0284C7) : const Color(0x660284C7)) : const Color(0xDD1A1A1A),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: enabled ? Colors.white : Colors.white38, size: 28),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: enabled ? Colors.white : Colors.white38, fontSize: 22)),
          ]),
        ),
      ),
    );
  }
}
