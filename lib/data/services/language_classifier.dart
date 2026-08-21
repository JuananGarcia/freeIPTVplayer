import '../../domain/entities/media_language.dart';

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
  static const Map<String, MediaLanguage> _countryWords = {
    // Spanish-speaking
    'espana': MediaLanguage.spanish,
    'españa': MediaLanguage.spanish,
    'spain': MediaLanguage.spanish,
    'spanish': MediaLanguage.spanish,
    'castellano': MediaLanguage.spanish,
    'español': MediaLanguage.spanish,
    'espanol': MediaLanguage.spanish,
    'latino': MediaLanguage.spanish,
    'latina': MediaLanguage.spanish,
    'latam': MediaLanguage.spanish,
    'mexico': MediaLanguage.spanish,
    'méxico': MediaLanguage.spanish,
    'argentina': MediaLanguage.spanish,
    'colombia': MediaLanguage.spanish,
    'chile': MediaLanguage.spanish,
    'peru': MediaLanguage.spanish,
    'venezuela': MediaLanguage.spanish,
    'uruguay': MediaLanguage.spanish,
    'ecuador': MediaLanguage.spanish,
    // English-speaking
    'usa': MediaLanguage.english,
    'united states': MediaLanguage.english,
    'uk': MediaLanguage.english,
    'england': MediaLanguage.english,
    'british': MediaLanguage.english,
    'ireland': MediaLanguage.english,
    'canada': MediaLanguage.english,
    'australia': MediaLanguage.english,
    'english': MediaLanguage.english,
    'ingles': MediaLanguage.english,
    'inglés': MediaLanguage.english,
    // French
    'france': MediaLanguage.french,
    'francia': MediaLanguage.french,
    'french': MediaLanguage.french,
    'francais': MediaLanguage.french,
    'français': MediaLanguage.french,
    'frances': MediaLanguage.french,
    'belgique': MediaLanguage.french,
    'quebec': MediaLanguage.french,
    // Portuguese
    'portugal': MediaLanguage.portuguese,
    'brasil': MediaLanguage.portuguese,
    'brazil': MediaLanguage.portuguese,
    'portuguese': MediaLanguage.portuguese,
    'portugues': MediaLanguage.portuguese,
    'português': MediaLanguage.portuguese,
    // Italian
    'italia': MediaLanguage.italian,
    'italy': MediaLanguage.italian,
    'italian': MediaLanguage.italian,
    'italiano': MediaLanguage.italian,
    // German
    'deutschland': MediaLanguage.german,
    'germany': MediaLanguage.german,
    'alemania': MediaLanguage.german,
    'german': MediaLanguage.german,
    'deutsch': MediaLanguage.german,
    'austria': MediaLanguage.german,
    'schweiz': MediaLanguage.german,
    // Arabic
    'arabic': MediaLanguage.arabic,
    'arabe': MediaLanguage.arabic,
    'árabe': MediaLanguage.arabic,
    'maroc': MediaLanguage.arabic,
    'egypt': MediaLanguage.arabic,
    'qatar': MediaLanguage.arabic,
    'saudi': MediaLanguage.arabic,
  };

  /// ISO-ish tags that appear as `|ES|`, `[EN]`, `(FR)` or a `tvg-id` suffix.
  static const Map<String, MediaLanguage> _codeTags = {
    'es': MediaLanguage.spanish,
    'esp': MediaLanguage.spanish,
    'mx': MediaLanguage.spanish,
    'ar': MediaLanguage.spanish,
    'co': MediaLanguage.spanish,
    'cl': MediaLanguage.spanish,
    'pe': MediaLanguage.spanish,
    've': MediaLanguage.spanish,
    'en': MediaLanguage.english,
    'eng': MediaLanguage.english,
    'us': MediaLanguage.english,
    'uk': MediaLanguage.english,
    'gb': MediaLanguage.english,
    'ca': MediaLanguage.english,
    'au': MediaLanguage.english,
    'ie': MediaLanguage.english,
    'fr': MediaLanguage.french,
    'fra': MediaLanguage.french,
    'be': MediaLanguage.french,
    'pt': MediaLanguage.portuguese,
    'br': MediaLanguage.portuguese,
    'it': MediaLanguage.italian,
    'ita': MediaLanguage.italian,
    'de': MediaLanguage.german,
    'deu': MediaLanguage.german,
    'ger': MediaLanguage.german,
    'at': MediaLanguage.german,
    'ch': MediaLanguage.german,
    'sa': MediaLanguage.arabic,
    'eg': MediaLanguage.arabic,
    'ma': MediaLanguage.arabic,
    'qa': MediaLanguage.arabic,
  };

  /// Words that only really occur in one language's programme titles.
  static const Map<String, MediaLanguage> _stopWords = {
    'noticias': MediaLanguage.spanish,
    'deportes': MediaLanguage.spanish,
    'peliculas': MediaLanguage.spanish,
    'películas': MediaLanguage.spanish,
    'infantil': MediaLanguage.spanish,
    'telediario': MediaLanguage.spanish,
    'canal': MediaLanguage.spanish,
    'news': MediaLanguage.english,
    'sports': MediaLanguage.english,
    'movies': MediaLanguage.english,
    'kids': MediaLanguage.english,
    'nouvelles': MediaLanguage.french,
    'journal': MediaLanguage.french,
    'chaine': MediaLanguage.french,
    'chaîne': MediaLanguage.french,
    'cinema': MediaLanguage.french,
    'notícias': MediaLanguage.portuguese,
    'desporto': MediaLanguage.portuguese,
    'filmes': MediaLanguage.portuguese,
    'criancas': MediaLanguage.portuguese,
    'crianças': MediaLanguage.portuguese,
    'notizie': MediaLanguage.italian,
    'sportivo': MediaLanguage.italian,
    'bambini': MediaLanguage.italian,
    'nachrichten': MediaLanguage.german,
    'kinder': MediaLanguage.german,
    'sender': MediaLanguage.german,
  };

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
