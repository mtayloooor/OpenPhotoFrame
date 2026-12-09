import 'dart:convert';
import 'dart:io';

/// Reads a photo's caption from a small text file next to it.
///
/// For `IMG_1121.jpeg` it looks for `IMG_1121.txt` (or `.TXT`), then
/// `IMG_1121.jpeg.txt`. The text is read as UTF-8 (a BOM is ignored),
/// trimmed, and cut at [maxChars]. Read each time a photo is shown, so an
/// edited caption appears the next time that photo comes round.
class CaptionLoader {
  static const maxChars = 400;

  static Future<String?> load(File photo) async {
    final path = photo.path;
    final dot = path.lastIndexOf('.');
    final slash = path.lastIndexOf('/');
    final stem = dot > slash ? path.substring(0, dot) : path;
    for (final candidate in ['$stem.txt', '$stem.TXT', '$path.txt']) {
      try {
        final file = File(candidate);
        if (!await file.exists()) continue;
        if (await file.length() > 64 * 1024) return null; // not a caption
        var text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
        if (text.startsWith('\uFEFF')) text = text.substring(1);
        text = text.trim();
        if (text.isEmpty) return null;
        if (text.length > maxChars) {
          text = '${text.substring(0, maxChars).trimRight()}…';
        }
        return text;
      } catch (_) {
        // Unreadable: try the next name
      }
    }
    return null;
  }
}
