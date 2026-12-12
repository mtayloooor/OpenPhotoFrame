import 'dart:io' show Platform;
import 'dart:ui' show FontVariation;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/models/overlay_line_order.dart';
import '../../domain/models/overlay_text_style.dart';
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
  final OverlayTextStyle captionStyle;
  final OverlayTextStyle dateStyle; // The date and place lines
  final String? locationName; // Resolved location name from geocoding
  final String font; // A key of OverlayFont.all, e.g. 'script'
  final List<String> order; // See OverlayLineOrder

  const PhotoInfoOverlay({
    super.key,
    required this.photo,
    required this.position,
    this.showDateAndPlace = true,
    this.caption,
    this.dateFormat = 'full',
    this.dateFallbackToFile = false,
    this.captionStyle = const OverlayTextStyle(),
    this.dateStyle = const OverlayTextStyle(),
    this.locationName,
    this.font = 'default',
    this.order = OverlayLineOrder.defaultOrder,
  });

  /// Formats the date in the chosen style. The order of day/month/year comes
  /// from the app's language (e.g. "25 December 2024" in English), month and
  /// day names from the platform locale.
  String _formatDate(BuildContext context, DateTime date) =>
      formatDate(context, date, dateFormat);

  /// Also used by the settings preview.
  static String formatDate(BuildContext context, DateTime date, String dateFormat) {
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
    String? dateText;
    String? placeText;

    if (showDateAndPlace) {
      // Capture date from EXIF; the file date only if that fallback is on
      final date = photo.captureDate ??
          (dateFallbackToFile && photo.exifLoaded ? photo.date : null);
      if (date != null) {
        dateText = _formatDate(context, date);
      }

      // Add location if available
      if (locationName != null && locationName!.isNotEmpty) {
        placeText = locationName;
      }
    }

    return OverlayTextBlock(
      caption: caption,
      date: dateText,
      place: placeText,
      order: order,
      position: position,
      font: font,
      captionStyle: captionStyle,
      dateStyle: dateStyle,
    );
  }
}

/// The overlay's text, placed in a corner of the screen: the caption, date
/// and place lines in the chosen order. Used by the slideshow and the settings
/// preview, so the preview looks exactly like the frame.
class OverlayTextBlock extends StatelessWidget {
  final String? caption;
  final String? date;
  final String? place;
  final List<String> order; // See OverlayLineOrder
  final String position; // 'bottomRight', 'bottomLeft', 'topRight', 'topLeft'
  final String font; // A key of OverlayFont.all
  final OverlayTextStyle captionStyle;
  final OverlayTextStyle dateStyle;

  const OverlayTextBlock({
    super.key,
    required this.caption,
    required this.date,
    required this.place,
    this.order = OverlayLineOrder.defaultOrder,
    required this.position,
    required this.font,
    required this.captionStyle,
    required this.dateStyle,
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

  bool get _leftAligned => position == 'bottomLeft' || position == 'topLeft';

  @override
  Widget build(BuildContext context) {
    bool has(String? s) => s != null && s.isNotEmpty;
    if (!has(caption) && !has(date) && !has(place)) {
      return const SizedBox.shrink();
    }

    final maxWidth = MediaQuery.of(context).size.width * 0.6;
    final textAlign = _leftAligned ? TextAlign.left : TextAlign.right;

    Widget? line(String key) {
      switch (key) {
        case OverlayLineOrder.caption:
          if (!has(caption)) return null;
          // A caption wraps to at most 4 lines within 60% of the screen width.
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Text(
              caption!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: textStyle(font, captionStyle),
            ),
          );
        case OverlayLineOrder.date:
          return has(date) ? Text(date!, style: textStyle(font, dateStyle)) : null;
        case OverlayLineOrder.place:
          return has(place) ? Text(place!, style: textStyle(font, dateStyle)) : null;
      }
      return null;
    }

    return Align(
      alignment: _alignment,
      child: Padding(
        padding: _padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              _leftAligned ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            for (final key in OverlayLineOrder.normalise(order))
              if (line(key) case final widget?) widget,
          ],
        ),
      ),
    );
  }

  /// White text with a soft shadow, in the chosen font and style.
  static TextStyle textStyle(String fontKey, OverlayTextStyle style) {
    final font = OverlayFont.byKey(fontKey);
    // The variable fonts take their weight from the 'wght' axis.
    List<FontVariation>? variations = font.variations;
    if (style.bold && variations != null) {
      variations = [
        for (final v in variations)
          if (v.axis == 'wght') const FontVariation('wght', 700) else v,
      ];
    }
    return TextStyle(
      fontFamily: font.family,
      fontVariations: variations,
      fontSize: style.fontSize * font.scale,
      fontWeight: style.bold ? FontWeight.w700 : FontWeight.w400,
      fontStyle: style.italic ? FontStyle.italic : FontStyle.normal,
      decoration: style.underline ? TextDecoration.underline : TextDecoration.none,
      decorationColor: Colors.white,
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
