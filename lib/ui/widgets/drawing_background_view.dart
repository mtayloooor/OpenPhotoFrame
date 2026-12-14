import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';

/// A drawing's background (fork feature): its colour, or its photo from this
/// frame's own copy, or the server's if this frame doesn't have it. A photo
/// with `contain` shows whole over a blurred fill (like the slideshow);
/// otherwise it's cropped to fill (older drawings).
class DrawingBackgroundView extends StatelessWidget {
  const DrawingBackgroundView({super.key, required this.service, required this.background, this.cacheWidth = 1280});

  final DrawingService service;
  final DrawingBackground background;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final bg = background;
    if (!bg.isPhoto) return ColoredBox(color: bg.color);
    final local = service.localPhoto(bg.path!);
    final ImageProvider image;
    if (local != null) {
      image = ResizeImage(FileImage(local), width: cacheWidth, policy: ResizeImagePolicy.fit, height: cacheWidth);
    } else {
      final r = service.remotePhoto(bg.path!);
      image = ResizeImage(NetworkImage(r.url, headers: r.headers),
          width: cacheWidth, height: cacheWidth, policy: ResizeImagePolicy.fit);
    }
    return DrawingPhoto(image: image, contain: bg.contain, blur: bg.blur);
  }
}

/// A photo filling its box: cropped ([contain] false), or whole ([contain] true)
/// over a blurred, darkened copy of itself ([blur]) or black.
class DrawingPhoto extends StatelessWidget {
  const DrawingPhoto({super.key, required this.image, required this.contain, this.blur = true});

  final ImageProvider image;
  final bool contain;
  final bool blur;

  Widget _img(BoxFit fit) => Image(
        image: image,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF111111)),
      );

  @override
  Widget build(BuildContext context) {
    if (!contain) return _img(BoxFit.cover);
    return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
        if (blur) ...[
          ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: _img(BoxFit.cover)),
          const ColoredBox(color: Color(0x66000000)),
        ] else
          const ColoredBox(color: Colors.black),
        _img(BoxFit.contain),
      ]),
    );
  }
}
