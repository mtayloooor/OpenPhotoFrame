import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/photo_entry.dart';
import '../../l10n/app_localizations.dart';
import 'overlay_fonts.dart';

/// Overlay widget that displays photo metadata (caption, date, location).
class PhotoInfoOverlay extends StatelessWidget {
  final PhotoEntry photo;
  final bool showDateAndPlace; // The "photo info" setting: date and location
  final String? caption; // From <photo name>.txt, if captions are on
  final String dateFormat; // See ConfigProvider.photoDateFormat
  final bool dateFallbackToFile; // Use the file date when there is no EXIF date
  final String position; // 'bottomRight', 'bottomLeft', 'topRight', 'topLeft'
  final String size; // 'small', 'medium', 'large'
  final String? locationName; // Resolved location name from geocoding
  final String font; // A key of OverlayFont.all, e.g. 'script'

  const PhotoInfoOverlay({
    super.key,
    required this.photo,
    required this.position,
    this.showDateAndPlace = true,
    this.caption,
    this.dateFormat = 'full',
    this.dateFallbackToFile = false,
    this.size = 'small',
    this.locationName,
    this.font = 'default',
  });

  Alignment get _alignment {
    switch (position) {
      case 'bottomLeft':
        return Alignment.bottomLeft;
      case 'topRight':
        return Alignment.topRight;
      case 'topLeft':
        return Alignment.topLeft;
      case 'bottomRight':
      default:
        return Alignment.bottomRight;
    }
  }

  EdgeInsets get _padding {
    const base = 24.0;
    switch (position) {
      case 'bottomLeft':
        return const EdgeInsets.only(left: base, bottom: base);
      case 'topRight':
        return const EdgeInsets.only(right: base, top: base);
      case 'topLeft':
        return const EdgeInsets.only(left: base, top: base);
      case 'bottomRight':
      default:
        return const EdgeInsets.only(right: base, bottom: base);
    }
  }

  CrossAxisAlignment get _crossAxisAlignment {
    switch (position) {
      case 'bottomLeft':
      case 'topLeft':
        return CrossAxisAlignment.start;
      case 'bottomRight':
      case 'topRight':
      default:
        return CrossAxisAlignment.end;
    }
  }

  /// Formats the date in the chosen style. The order of day/month/year comes
  /// from the app's language (e.g. "25 December 2024" in English), month and
  /// day names from the platform locale.
  String _formatDate(BuildContext context, DateTime date) {
    final l10n = AppLocalizations.of(context)!;
    // Get platform locale (e.g. "de_DE.UTF-8" on Linux)
    final platformLocale = Platform.localeName;
    // Extract language code (e.g. "de_DE" from "de_DE.UTF-8")
    final localeCode = platformLocale.split('.').first.replaceAll('-', '_');
    String pattern(String p) {
      try {
        return DateFormat(p, localeCode).format(date);
      } catch (_) {
        return DateFormat(p).format(date);
      }
    }

    switch (dateFormat) {
      case 'weekday':
        return pattern(l10n.datePatternWeekday);
      case 'monthYear':
        return pattern('MMMM y');
      case 'year':
        return pattern('y');
      case 'numeric':
        return pattern(l10n.datePatternNumeric);
      case 'relative':
        return _relative(l10n, date);
      case 'full':
      default:
        return pattern(l10n.datePatternFull);
    }
  }

  /// "Today", "Yesterday", "12 days ago", "3 months ago", "5 years ago".
  static String _relative(AppLocalizations l10n, DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return l10n.dateToday;
    var months = (today.year - day.year) * 12 + today.month - day.month;
    if (today.day < day.day) months--;
    if (months < 1) return l10n.dateDaysAgo(days);
    if (months < 12) return l10n.dateMonthsAgo(months);
    return l10n.dateYearsAgo(months ~/ 12);
  }

  @override
  Widget build(BuildContext context) {
    // Build info lines
    final List<String> infoLines = [];

    // Caption first, above the date
    final hasCaption = caption != null && caption!.isNotEmpty;

    if (showDateAndPlace) {
      // Capture date from EXIF; the file date only if that fallback is on
      final date = photo.captureDate ??
          (dateFallbackToFile && photo.exifLoaded ? photo.date : null);
      if (date != null) {
        infoLines.add(_formatDate(context, date));
      }

      // Add location if available
      if (locationName != null && locationName!.isNotEmpty) {
        infoLines.add(locationName!);
      }
    }
    
    if (infoLines.isEmpty && !hasCaption) {
      return const SizedBox.shrink();
    }

    final maxWidth = MediaQuery.of(context).size.width * 0.6;

    return Align(
      alignment: _alignment,
      child: Padding(
        padding: _padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: _crossAxisAlignment,
          children: [
            if (hasCaption) _buildCaption(caption!, maxWidth),
            ...infoLines.map((line) => _buildTextLine(line)),
          ],
        ),
      ),
    );
  }

  double get _fontSize {
    final scale = OverlayFont.byKey(font).scale;
    switch (size) {
      case 'large':
        return 48 * scale;
      case 'medium':
        return 39 * scale;
      case 'small':
      default:
        return 30 * scale;
    }
  }

  TextAlign get _textAlign =>
      _crossAxisAlignment == CrossAxisAlignment.start ? TextAlign.left : TextAlign.right;

  /// A caption wraps to at most 4 lines within 60% of the screen width.
  Widget _buildCaption(String text, double maxWidth) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text(
        text,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        textAlign: _textAlign,
        style: _textStyle,
      ),
    );
  }

  Widget _buildTextLine(String text) {
    return Text(
      text,
      style: _textStyle,
    );
  }

  TextStyle get _textStyle {
    return TextStyle(
        fontFamily: OverlayFont.byKey(font).family,
        fontVariations: OverlayFont.byKey(font).variations,
        fontSize: _fontSize,
        fontWeight: FontWeight.w400,
        color: Colors.white,
        shadows: const [
          // Shadow for readability on any background
          Shadow(
            offset: Offset(1, 1),
            blurRadius: 4,
            color: Colors.black54,
          ),
          Shadow(
            offset: Offset(-1, -1),
            blurRadius: 4,
            color: Colors.black26,
          ),
        ],
    );
  }
}
