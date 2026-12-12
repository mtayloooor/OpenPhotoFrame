/// How one line of the photo overlay looks: the caption, or the date/place.
///
/// Stored in the config as a small map, e.g.
/// `"caption_text_style": {"size": "medium", "bold": true, "italic": false, "underline": false}`.
class OverlayTextStyle {
  final String size; // One of [sizes]
  final bool bold;
  final bool italic;
  final bool underline;

  const OverlayTextStyle({
    this.size = 'small',
    this.bold = false,
    this.italic = false,
    this.underline = false,
  });

  /// Smallest to largest. 'small', 'medium' and 'large' match the old
  /// single "photo_info_size" setting.
  static const sizes = ['xsmall', 'small', 'medium', 'large', 'xlarge'];

  /// Font size in logical pixels (before the font's own scale).
  double get fontSize {
    switch (size) {
      case 'xsmall':
        return 24;
      case 'medium':
        return 39;
      case 'large':
        return 48;
      case 'xlarge':
        return 60;
      case 'small':
      default:
        return 30;
    }
  }

  OverlayTextStyle copyWith({String? size, bool? bold, bool? italic, bool? underline}) {
    return OverlayTextStyle(
      size: size ?? this.size,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
    );
  }

  /// Reads a stored map; anything missing or wrong falls back to [fallbackSize]
  /// and plain text.
  factory OverlayTextStyle.fromMap(Object? value, {String fallbackSize = 'small'}) {
    final map = value is Map ? value : const {};
    final size = map['size'];
    return OverlayTextStyle(
      size: size is String && sizes.contains(size)
          ? size
          : (sizes.contains(fallbackSize) ? fallbackSize : 'small'),
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      underline: map['underline'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'size': size,
        'bold': bold,
        'italic': italic,
        'underline': underline,
      };

  @override
  bool operator ==(Object other) =>
      other is OverlayTextStyle &&
      other.size == size &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline;

  @override
  int get hashCode => Object.hash(size, bold, italic, underline);

  /// Short text for widget keys, e.g. "medium-b-i-".
  String get key => '$size-${bold ? 'b' : ''}-${italic ? 'i' : ''}-${underline ? 'u' : ''}';
}
