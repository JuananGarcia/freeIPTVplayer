// GENERATED FILE — DO NOT EDIT BY HAND.
//
// Source: shared/rules/categories.json, shared/rules/languages.json
// Regenerate: dart run tool/gen_shared_rules.dart
//
// These tables are shared, as data, with the native Apple TV and
// Tizen/webOS clients. Order is significant: every classifier returns
// the first match.

import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';

/// Category keywords, most specific bucket first.
const List<(MediaCategory, List<String>)> kCategoryKeywords = [
  (
    MediaCategory.adult,
    [
      'adult',
      'adulto',
      'xxx',
      '+18',
      'porn',
      'erotic',
    ],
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
    [
      'serie',
      'series',
      'tv show',
      'shows',
      'temporada',
      'season',
      'episodi',
    ],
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

/// Country / region words mapped to the language they imply.
///
/// Iteration order is insertion order, and it is significant.
const Map<String, MediaLanguage> kCountryWords = {
};

/// ISO-ish tags as they appear in `|ES|`, `[EN]`, `(FR)` or a tvg-id suffix.
///
/// Iteration order is insertion order, and it is significant.
const Map<String, MediaLanguage> kCodeTags = {
};

/// Words that only really occur in one language's programme titles.
///
/// Iteration order is insertion order, and it is significant.
const Map<String, MediaLanguage> kStopWords = {
};

