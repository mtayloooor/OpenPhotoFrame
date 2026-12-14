import 'dart:ui';

/// Drawings sent between this frame and the home server's drawing service (fork feature).
///
/// The format matches the server (Home Dashboard's server/drawings.js) and its web page:
/// a stroke is `{c: '#rrggbb', w: width as a fraction of the drawing's width, t: ms after
/// the drawing's first stroke began, p: [[x, y, ms into this stroke], …]}`, with x and y
/// as fractions of the drawing area. So it plays back the way it was drawn, on any screen.

/// Pauses between strokes longer than this are shortened on playback.
const int maxGapMs = 600;

/// Both frames are 1280x800, so every drawing area is 16:10.
const double drawingAspect = 1.6;

class DrawingPoint {
  final double x;
  final double y;
  final int ms;
  const DrawingPoint(this.x, this.y, this.ms);
}

class DrawingStroke {
  final Color color;
  final double width; // fraction of the drawing's width
  final int t; // ms after the drawing's first stroke began
  final List<DrawingPoint> points;

  DrawingStroke({required this.color, required this.width, required this.t, required this.points});

  /// How long the stroke took to draw.
  int get length => points.isEmpty ? 0 : points.last.ms;

  factory DrawingStroke.fromJson(Map<String, dynamic> j) {
    final p = (j['p'] as List)
        .map((q) => DrawingPoint((q[0] as num).toDouble(), (q[1] as num).toDouble(), (q[2] as num).toInt()))
        .toList();
    return DrawingStroke(
      color: parseHexColor(j['c'] as String? ?? '#111111'),
      width: (j['w'] as num).toDouble(),
      t: (j['t'] as num).toInt(),
      points: p,
    );
  }

  Map<String, dynamic> toJson() => {
        'c': colorToHex(color),
        'w': width,
        't': t,
        'p': [
          for (final q in points)
            [
              (q.x * 1e4).roundToDouble() / 1e4,
              (q.y * 1e4).roundToDouble() / 1e4,
              q.ms,
            ]
        ],
      };
}

/// A drawing's background: a blank page of one colour, or one of the shared photos
/// (`path` is relative to the shared photo folder, the same on the frame and the server).
class DrawingBackground {
  final String type; // 'blank' | 'photo'
  final Color color;
  final String? path;

  /// For a photo: true shows all of it, with [blur] borders (a blurred copy) or
  /// black ones; false crops it to fill the area. The sender picks it from the
  /// receiving frame's photo layout setting; older drawings were cropped.
  final bool contain;
  final bool blur;

  const DrawingBackground.blank(this.color)
      : type = 'blank',
        path = null,
        contain = false,
        blur = true;
  const DrawingBackground.photo(String this.path, {this.contain = false, this.blur = true})
      : type = 'photo',
        color = const Color(0xFF111111);

  bool get isPhoto => type == 'photo' && path != null;

  factory DrawingBackground.fromJson(Map<String, dynamic>? j) {
    if (j != null && j['type'] == 'photo' && j['path'] is String) {
      return DrawingBackground.photo(j['path'] as String, contain: j['fit'] == 'contain', blur: j['blur'] != false);
    }
    return DrawingBackground.blank(parseHexColor(j?['color'] as String? ?? '#ffffff'));
  }

  Map<String, dynamic> toJson() => isPhoto
      ? {'type': 'photo', 'path': path, 'fit': contain ? 'contain' : 'cover', if (contain && !blur) 'blur': false}
      : {'type': 'blank', 'color': colorToHex(color)};
}

class DrawingReaction {
  final String emoji;
  final int at;
  const DrawingReaction(this.emoji, this.at);
}

/// A drawing as the server lists it (strokes only when fetched on their own).
class Drawing {
  final String id;
  final String from;
  final String to;
  final int createdAt;
  final double aspect;
  final DrawingBackground background;
  final List<DrawingStroke> strokes;
  final int? shownAt;
  final int? seenAt;
  final List<DrawingReaction> reactions;

  Drawing({
    required this.id,
    required this.from,
    required this.to,
    required this.createdAt,
    required this.aspect,
    required this.background,
    this.strokes = const [],
    this.shownAt,
    this.seenAt,
    this.reactions = const [],
  });

  factory Drawing.fromJson(Map<String, dynamic> j) => Drawing(
        id: j['id'] as String,
        from: j['from'] as String? ?? '',
        to: j['to'] as String? ?? '',
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
        aspect: (j['aspect'] as num?)?.toDouble() ?? drawingAspect,
        background: DrawingBackground.fromJson(j['background'] as Map<String, dynamic>?),
        strokes: [
          for (final s in (j['strokes'] as List? ?? const [])) DrawingStroke.fromJson(s as Map<String, dynamic>)
        ],
        shownAt: (j['shownAt'] as num?)?.toInt(),
        seenAt: (j['seenAt'] as num?)?.toInt(),
        reactions: [
          for (final r in (j['reactions'] as List? ?? const []))
            DrawingReaction(r['emoji'] as String, (r['at'] as num).toInt())
        ],
      );
}

/// When each stroke starts on playback: as drawn, with long pauses shortened to [maxGapMs].
/// Strokes drawn at the same time (two fingers) still overlap.
class DrawingTimeline {
  final List<({DrawingStroke stroke, int at})> items;
  final int total;
  DrawingTimeline._(this.items, this.total);

  factory DrawingTimeline.of(List<DrawingStroke> strokes) {
    final sorted = [...strokes]..sort((a, b) => a.t.compareTo(b.t));
    var shift = 0;
    int? lastEnd;
    var total = 0;
    final items = <({DrawingStroke stroke, int at})>[];
    for (final k in sorted) {
      if (lastEnd != null && k.t - lastEnd > maxGapMs) shift += k.t - lastEnd - maxGapMs;
      final at = k.t - shift;
      final end = k.t + k.length;
      lastEnd = lastEnd == null ? end : (end > lastEnd ? end : lastEnd);
      if (at + k.length > total) total = at + k.length;
      items.add((stroke: k, at: at));
    }
    return DrawingTimeline._(items, total);
  }
}

Color parseHexColor(String hex) {
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h.length == 6 ? 'ff$h' : h, radix: 16) ?? 0xff111111;
  return Color(v);
}

String colorToHex(Color c) {
  final v = c.toARGB32() & 0xffffff;
  return '#${v.toRadixString(16).padLeft(6, '0')}';
}
