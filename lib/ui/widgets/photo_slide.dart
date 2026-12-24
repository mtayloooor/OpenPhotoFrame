import 'dart:ui';
import 'package:flutter/material.dart';
import '../../domain/models/photo_entry.dart';

/// One slide. [fit] is the photo layout setting:
/// - 'fit': the whole photo, letterboxed (blurred or black borders)
/// - 'fill': cover the whole screen, cropping the edges
/// - 'smart': fill when the photo's shape is close to the screen's
///   (same orientation, aspect ratios within [smartTolerance]), else fit
class PhotoSlide extends StatefulWidget {
  final PhotoEntry photo;
  final Size screenSize;
  final bool blurBorders;
  final String fit;

  /// How far apart the photo's and screen's aspect ratios may be for 'smart'
  /// to fill: 1.3 fills a 4:3 photo on a 16:10 screen, but never a portrait
  /// photo on a landscape screen.
  static const smartTolerance = 1.3;

  const PhotoSlide({
    super.key,
    required this.photo,
    required this.screenSize,
    required this.blurBorders,
    this.fit = 'fit',
  });

  /// Creates a ResizeImage provider optimized for the screen size.
  /// This significantly speeds up decoding on slower devices.
  static ImageProvider createOptimizedProvider(PhotoEntry photo, Size screenSize) {
    // Use the larger dimension to ensure the image covers the screen
    // Adding some buffer for quality (1.2x)
    final targetSize = (screenSize.longestSide * 1.2).toInt();
    return ResizeImage(
      _PhotoFileImage(photo.file, photo.date),
      width: targetSize,
      height: targetSize,
      policy: ResizeImagePolicy.fit,
    );
  }

  /// Whether a photo of [photoAspect] (width / height; null while unknown) fills
  /// a box of [boxAspect] under layout [fit], rather than showing whole.
  static bool fills(String fit, double? photoAspect, double boxAspect) {
    switch (fit) {
      case 'fill':
        return true;
      case 'smart':
        final photo = photoAspect;
        if (photo == null || boxAspect <= 0) return false;
        final sameOrientation = (photo >= 1) == (boxAspect >= 1);
        final ratio = photo > boxAspect ? photo / boxAspect : boxAspect / photo;
        return sameOrientation && ratio <= smartTolerance;
      default:
        return false;
    }
  }

  @override
  State<PhotoSlide> createState() => _PhotoSlideState();
}

class _PhotoSlideState extends State<PhotoSlide> {
  late ImageProvider _imageProvider;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _imageAspect; // width / height, once decoded

  @override
  void initState() {
    super.initState();
    _setUp();
  }

  @override
  void didUpdateWidget(PhotoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.file.path != widget.photo.file.path ||
        oldWidget.photo.date != widget.photo.date ||
        oldWidget.screenSize != widget.screenSize) {
      _stopListening();
      _imageAspect = null;
      _setUp();
    }
  }

  void _setUp() {
    // Use ResizeImage for faster decoding - loads image at screen resolution
    _imageProvider = PhotoSlide.createOptimizedProvider(widget.photo, widget.screenSize);
    // The aspect ratio is only needed for 'smart'; the decoded image is
    // shared with the Image widgets through the image cache.
    _stream = _imageProvider.resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, _) {
      final aspect = info.image.width / info.image.height;
      if (mounted && aspect != _imageAspect) setState(() => _imageAspect = aspect);
    }, onError: (_, __) {});
    _stream!.addListener(_listener!);
  }

  void _stopListening() {
    if (_stream != null && _listener != null) _stream!.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  BoxFit get _boxFit {
    final size = widget.screenSize;
    final screen = size.height == 0 ? 0.0 : size.width / size.height;
    return PhotoSlide.fills(widget.fit, _imageAspect, screen) ? BoxFit.cover : BoxFit.contain;
  }

  @override
  Widget build(BuildContext context) {
    final boxFit = _boxFit;
    // Borders only show when the photo doesn't cover the screen
    final showBorders = boxFit == BoxFit.contain;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (showBorders && widget.blurBorders) ...[
          Image(
            image: _imageProvider,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
            color: Colors.black.withOpacity(0.4),
            ),
          ),
        ] else
          Container(
            color: Colors.black,
          ),
        // 2. Main Image
        // Positioned.fill gives the Image tight (full-screen) constraints so
        // BoxFit.contain scales the photo up as well as down. A plain Center
        // would leave the Image at its intrinsic size, so smaller-than-screen
        // photos would not be scaled up. The image stays centered via the
        // default alignment.
        Positioned.fill(
          child: Image(
            image: _imageProvider,
            fit: boxFit,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        ),
      ],
    );
  }
}

/// A [FileImage] that also goes by the file's date, so a photo replaced under
/// the same name isn't shown from the image cache as it was before.
class _PhotoFileImage extends FileImage {
  const _PhotoFileImage(super.file, this.date);

  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is _PhotoFileImage && super == other && other.date == date;

  @override
  int get hashCode => Object.hash(super.hashCode, date);
}
