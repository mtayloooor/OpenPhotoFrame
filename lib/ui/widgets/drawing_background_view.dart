import 'package:flutter/material.dart';

import '../../domain/models/drawing.dart';
import '../../infrastructure/services/drawing_service.dart';

/// A drawing's background (fork feature): its colour, or its photo from this
/// frame's own copy, or the server's if this frame doesn't have it.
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
    if (local != null) return Image.file(local, fit: BoxFit.cover, cacheWidth: cacheWidth, gaplessPlayback: true);
    final r = service.remotePhoto(bg.path!);
    return Image.network(r.url, headers: r.headers, fit: BoxFit.cover, cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF111111)));
  }
}
