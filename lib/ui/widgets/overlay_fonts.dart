import 'dart:ui' show FontVariation;

/// The fonts offered for the photo info / caption overlay.
///
/// The keys are stored in the config as `metadata_font`. The bundled files are
/// in assets/fonts (all SIL Open Font License, see the OFL-*.txt files there).
class OverlayFont {
  final String key;
  final String? family; // null = the app's default font (Roboto on Android)
  final double scale; // Some faces look small at the same point size
  final List<FontVariation>? variations; // For the variable fonts

  const OverlayFont(this.key, this.family, {this.scale = 1.0, this.variations});

  static const List<OverlayFont> all = [
    OverlayFont('default', null),
    OverlayFont('script', 'RougeScript'),
    OverlayFont('serif', 'PlayfairDisplay',
        variations: [FontVariation('wght', 400)]),
    OverlayFont('handwritten', 'Caveat',
        scale: 1.15, variations: [FontVariation('wght', 500)]),
    OverlayFont('rounded', 'Quicksand',
        variations: [FontVariation('wght', 500)]),
    OverlayFont('geometric', 'Montserrat',
        variations: [FontVariation('wght', 500)]),
    OverlayFont('modern', 'Inter',
        variations: [FontVariation('wght', 500)]),
  ];

  static OverlayFont byKey(String key) =>
      all.firstWhere((f) => f.key == key, orElse: () => all.first);
}
