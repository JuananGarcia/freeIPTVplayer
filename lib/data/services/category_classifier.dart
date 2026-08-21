import '../../domain/entities/media_category.dart';

/// Maps the free-text `group-title` of an M3U entry onto a [MediaCategory].
///
/// Playlist authors write anything they like — "ES| DEPORTES", "Sports FHD",
/// "🇪🇸 CINE 4K". Matching is therefore done on a normalised, accent-stripped,
/// lowercase form and against keyword lists rather than exact values.
class CategoryClassifier {
  const CategoryClassifier();

  /// Ordered most-specific first: `kids` before `entertainment` so that
  /// "Infantil / Entretenimiento" lands on kids.
  static const List<(MediaCategory, List<String>)> _keywords = [
    (
      MediaCategory.adult,
      ['adult', 'adulto', 'xxx', '+18', 'porn', 'erotic'],
    ),
    (
      MediaCategory.kids,
      [
        'infantil',
        'kids',
        'ninos',
        'children',
        'cartoon',
        'dibujos',
        'anime',
        'disney',
        'nick',
        'boing',
        'clan',
        'baby',
        'junior',
      ],
    ),
    (
      MediaCategory.sports,
      [
        'deporte',
        'sport',
        'futbol',
        'football',
        'soccer',
        'laliga',
        'liga',
        'dazn',
        'eurosport',
        'motor',
        'motogp',
        'f1',
        'formula',
        'nba',
        'nfl',
        'tenis',
        'tennis',
        'golf',
        'ciclismo',
        'boxeo',
        'ufc',
        'wwe',
        'esports',
        'champions',
        'premier',
      ],
    ),
    (
      MediaCategory.news,
      [
        'noticia',
        'news',
        'info',
        'actualidad',
        'nachrichten',
        'journal',
        'cnn',
        'bbc news',
        'bloomberg',
        'euronews',
        '24h',
        'al jazeera',
        'sky news',
        'politic',
        'economia',
      ],
    ),
    (
      MediaCategory.documentary,
      [
        'documental',
        'documentary',
        'docu',
        'discovery',
        'nat geo',
        'natgeo',
        'national geographic',
        'history',
        'historia',
        'animal planet',
        'odisea',
        'arte',
        'ciencia',
        'science',
      ],
    ),
    (
      MediaCategory.music,
      [
        'musica',
        'music',
        'mtv',
        'vh1',
        'radio',
        'concierto',
        'concert',
        'hits',
        'pop',
        'rock',
      ],
    ),
    (
      MediaCategory.series,
      ['serie', 'series', 'tv show', 'shows', 'temporada', 'season', 'episodi'],
    ),
    (
      MediaCategory.movies,
      [
        'cine',
        'movie',
        'pelicula',
        'film',
        'vod',
        'estreno',
        'premiere',
        'cinema',
        'hollywood',
        'accion',
        'terror',
        'thriller',
        'comedia',
        'drama',
        'romance',
      ],
    ),
    (
      MediaCategory.entertainment,
      [
        'entretenimiento',
        'entertainment',
        'general',
        'variedad',
        'variety',
        'reality',
        'lifestyle',
        'ocio',
        'talk',
        'generalista',
      ],
    ),
  ];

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
