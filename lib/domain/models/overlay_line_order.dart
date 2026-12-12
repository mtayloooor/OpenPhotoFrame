/// The order of the overlay's lines, top to bottom: the caption, the date and
/// the place. Stored in the config as `overlay_line_order`.
class OverlayLineOrder {
  static const caption = 'caption';
  static const date = 'date';
  static const place = 'place';

  static const defaultOrder = [caption, date, place];

  /// Every line exactly once: unknown or repeated entries are dropped, and
  /// missing ones are added at the end.
  static List<String> normalise(Object? value) {
    final result = <String>[];
    if (value is List) {
      for (final item in value) {
        if (item is String && defaultOrder.contains(item) && !result.contains(item)) {
          result.add(item);
        }
      }
    }
    for (final line in defaultOrder) {
      if (!result.contains(line)) result.add(line);
    }
    return result;
  }

  /// Moves [line] past the next (or, with [up], the previous) line that is in
  /// [visible], so hidden lines don't make an arrow seem to do nothing.
  static List<String> move(List<String> order, String line, {required bool up, required Set<String> visible}) {
    final list = List<String>.from(order);
    final from = list.indexOf(line);
    if (from < 0) return list;
    var to = from;
    do {
      to += up ? -1 : 1;
    } while (to >= 0 && to < list.length && !visible.contains(list[to]));
    if (to < 0 || to >= list.length) return list;
    list.removeAt(from);
    list.insert(to, line);
    return list;
  }
}
