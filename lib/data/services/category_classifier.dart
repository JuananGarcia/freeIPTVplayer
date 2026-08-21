import '../../domain/entities/media_category.dart';
import 'classification_rules.g.dart';

/// Maps the free-text `group-title` of an M3U entry onto a [MediaCategory].
///
/// Playlist authors write anything they like — "ES| DEPORTES", "Sports FHD",
/// "🇪🇸 CINE 4K". Matching is therefore done on a normalised, accent-stripped,
/// lowercase form and against keyword lists rather than exact values.
class CategoryClassifier {
  const CategoryClassifier();

  /// Ordered most-specific first: `kids` before `entertainment` so that
  /// "Infantil / Entretenimiento" lands on kids.
  ///
  /// The table itself lives in `shared/rules/categories.json` and is shared
  /// with the native TV clients; see that file before reordering anything.
  static const List<(MediaCategory, List<String>)> _keywords =
      kCategoryKeywords;

  /// Classifies using the group title first, falling back to the channel name.
  MediaCategory classify({String? groupTitle, String? name}) {
    for (final source in [groupTitle, name]) {
      if (source == null || source.isEmpty) continue;
      final normalized = normalize(source);
      for (final (category, keywords) in _keywords) {
        for (final keyword in keywords) {
          if (normalized.contains(keyword)) return category;
        }
      }
    }
    return MediaCategory.other;
  }

  /// Lowercases and strips accents, emoji and punctuation runs so that
  /// "🇪🇸 DEPORTES | LaLiga" and "deportes laliga" compare equal.
  static String normalize(String input) {
    final lowered = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lowered.runes) {
      final char = String.fromCharCode(rune);
      buffer.write(_accents[char] ?? char);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9\s]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static const Map<String, String> _accents = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c', 'ý': 'y',
  };
}
