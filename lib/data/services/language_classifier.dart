import '../../domain/entities/media_language.dart';
import 'classification_rules.g.dart';

/// Infers a stream's language from the scraps an M3U actually gives us:
/// the display title, the `group-title` and the `tvg-id` suffix.
///
/// Strategy, highest confidence first:
///  1. An explicit country/language tag in the title — `|ES|`, `[EN]`, `ES:`.
///  2. A `tvg-id` country suffix — `la1.es`, `bbc1.uk`.
///  3. A country or language word anywhere in the text — "España", "Latino".
///  4. Diacritics and stop-words characteristic of a language.
///
/// Nothing here does statistical language ID: playlist titles are 2–4 words
/// of proper nouns, which defeats n-gram models. Curated markers win.
class LanguageClassifier {
  const LanguageClassifier();

  /// Country / region words mapped to the language they imply.
  ///
  /// Table in `shared/rules/languages.json`, shared with the native TV
  /// clients. Iteration order is significant.
  static const Map<String, MediaLanguage> _countryWords = kCountryWords;

  /// ISO-ish tags that appear as `|ES|`, `[EN]`, `(FR)` or a `tvg-id` suffix.
  static const Map<String, MediaLanguage> _codeTags = kCodeTags;

  /// Words that only really occur in one language's programme titles.
  static const Map<String, MediaLanguage> _stopWords = kStopWords;

  /// Explicit tag delimiters: `|ES|`, `[ES]`, `(ES)`, `ES:` at the start.
  static final RegExp _bracketTag = RegExp(
    r'[\[\|\(]\s*([A-Za-z]{2,3})\s*[\]\|\)]',
  );
  static final RegExp _prefixTag = RegExp(r'^\s*([A-Za-z]{2,3})\s*[:\-]\s+');

  /// Arabic script — an unambiguous signal on its own.
  static final RegExp _arabicScript = RegExp(r'[؀-ۿ]');

  /// Classifies a channel or VOD title.
  ///
  /// [title] is the display name, [groupTitle] the `group-title` attribute and
  /// [tvgId] the `tvg-id`. Any of them may be null or empty.
  MediaLanguage classify({
    required String title,
    String? groupTitle,
    String? tvgId,
    String? tvgLanguage,
  }) {
    // 0. An explicit tvg-language attribute beats every heuristic.
    if (tvgLanguage != null && tvgLanguage.trim().isNotEmpty) {
      final direct = _fromToken(tvgLanguage);
      if (direct != MediaLanguage.unknown) return direct;
    }

    if (_arabicScript.hasMatch(title)) return MediaLanguage.arabic;

    // 1. Bracketed / prefixed country tags in the title, then the group.
    for (final text in [title, groupTitle]) {
      if (text == null || text.isEmpty) continue;
      final tagged = _fromExplicitTag(text);
      if (tagged != MediaLanguage.unknown) return tagged;
    }

    // 2. The tvg-id. Both of its parts are read, feed first.
    final byId = _fromTvgId(tvgId);
    if (byId != MediaLanguage.unknown) return byId;

    // 3. Country / language words anywhere in title or group.
    final haystack = '${title.toLowerCase()} ${groupTitle?.toLowerCase() ?? ''}';
    for (final entry in _countryWords.entries) {
      if (_containsWord(haystack, entry.key)) return entry.value;
    }

    // 4. Language-specific stop words — **title only**.
    //
    // Group titles are category labels, and aggregators overwhelmingly write
    // them in English ("News;Public", "Movies") regardless of what language
    // the channel actually broadcasts in. Reading stop words out of them
    // would label every Spanish news channel as English.
    final lowerTitle = title.toLowerCase();
    for (final entry in _stopWords.entries) {
      if (_containsWord(lowerTitle, entry.key)) return entry.value;
    }

    return MediaLanguage.unknown;
  }

  /// Reads a language out of a `tvg-id`.
  ///
  /// The de-facto convention (iptv-org and the providers that mirror it) is
  /// `Channel.<originCountry>@<feed>`:
  ///
  /// ```
  /// 3CatInfo.es@SD          → Catalan/Spanish channel, SD feed
  /// BobEsponja.de@ES        → German-origin brand, *Spanish* feed
  /// France24.fr@Spanish     → French-origin brand, *Spanish* feed
  /// Anaylos7.us@Spain       → US-origin brand, *Spanish* feed
  /// ```
  ///
  /// The feed qualifier is what the viewer actually hears, so it is read
  /// first; the origin country is only a fallback. Getting this backwards
  /// files a third of a Spanish playlist under German and English.
  ///
  /// Feed qualifiers that describe quality rather than language (`@SD`,
  /// `@1080p`) simply match nothing and fall through.
  MediaLanguage _fromTvgId(String? tvgId) {
    if (tvgId == null || tvgId.isEmpty) return MediaLanguage.unknown;

    final atIndex = tvgId.indexOf('@');
    if (atIndex != -1) {
      final feed = tvgId.substring(atIndex + 1).trim().toLowerCase();
      final byFeed = _codeTags[feed] ?? _countryWords[feed];
      if (byFeed != null) return byFeed;

      // Feeds are also written as run-together compounds with no separator
      // to split on — `@SpainLatinAmerica`, `@SpanishHD`. Substring matching
      // is limited to longer country words so that short codes like `es` or
      // `us` cannot fire inside an unrelated word.
      for (final entry in _countryWords.entries) {
        if (entry.key.length >= 5 && feed.contains(entry.key)) {
          return entry.value;
        }
      }
    }

    final beforeFeed = atIndex == -1 ? tvgId : tvgId.substring(0, atIndex);
    if (!beforeFeed.contains('.')) return MediaLanguage.unknown;

    // Trim a trailing index off the country, e.g. "la1.es2" → "es".
    final tail = beforeFeed.split('.').last.toLowerCase();
    final country = RegExp(r'^[a-z]{2,3}').firstMatch(tail)?.group(0);
    if (country == null) return MediaLanguage.unknown;

    return _codeTags[country] ?? MediaLanguage.unknown;
  }

  MediaLanguage _fromExplicitTag(String text) {
    for (final match in _bracketTag.allMatches(text)) {
      final found = _codeTags[match.group(1)!.toLowerCase()];
      if (found != null) return found;
    }
    final prefix = _prefixTag.firstMatch(text);
    if (prefix != null) {
      final found = _codeTags[prefix.group(1)!.toLowerCase()];
      if (found != null) return found;
    }
    return MediaLanguage.unknown;
  }

  MediaLanguage _fromToken(String token) {
    final normalized = token.trim().toLowerCase();
    return _codeTags[normalized] ??
        _countryWords[normalized] ??
        MediaLanguage.unknown;
  }

  /// Whole-word containment, so "ar" in "Arena" does not match Spanish.
  static bool _containsWord(String haystack, String needle) {
    var index = haystack.indexOf(needle);
    while (index != -1) {
      final beforeOk = index == 0 || !_isWordChar(haystack[index - 1]);
      final endIndex = index + needle.length;
      final afterOk =
          endIndex >= haystack.length || !_isWordChar(haystack[endIndex]);
      if (beforeOk && afterOk) return true;
      index = haystack.indexOf(needle, index + 1);
    }
    return false;
  }

  static bool _isWordChar(String char) =>
      RegExp(r'[a-z0-9áéíóúñüàèìòùçãõäöß]').hasMatch(char);
}
