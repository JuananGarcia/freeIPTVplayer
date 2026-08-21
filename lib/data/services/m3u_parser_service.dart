import '../../core/error/failures.dart';
import '../../domain/entities/channel_entity.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';
import 'category_classifier.dart';
import 'language_classifier.dart';

/// One `#EXTINF` entry, fully parsed but not yet persisted.
///
/// Ids are absent because they are assigned by the database on insert.
class ParsedEntry {
  const ParsedEntry({
    required this.title,
    required this.url,
    required this.kind,
    required this.category,
    required this.language,
    required this.sortIndex,
    this.tvgId,
    this.tvgName,
    this.logoUrl,
    this.groupTitle,
    this.duration,
    this.quality = StreamQuality.unknown,
    this.seriesTitle,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
    this.year,
    this.headers = const {},
  });

  final String title;
  final String url;
  final MediaKind kind;
  final MediaCategory category;
  final MediaLanguage language;

  /// Position in the source file, preserved so list order is stable.
  final int sortIndex;

  final String? tvgId;
  final String? tvgName;
  final String? logoUrl;
  final String? groupTitle;

  /// From the `#EXTINF:<duration>` field. Null when it is `-1` or absent
  /// (which is the case for every live channel).
  final Duration? duration;

  final StreamQuality quality;

  // --- Series decomposition (only set when [kind] is series) --------------
  final String? seriesTitle;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;

  final int? year;

  /// `#EXTVLCOPT` / `#EXTHTTP` values such as User-Agent or Referer, which
  /// many providers require for the stream to be accepted.
  final Map<String, String> headers;
}

/// The full result of parsing one playlist.
class M3uParseResult {
  const M3uParseResult({
    required this.entries,
    required this.malformedLines,
    required this.playlistAttributes,
  });

  final List<ParsedEntry> entries;

  /// Count of `#EXTINF` lines that had to be skipped — surfaced in settings
  /// so a broken provider list is visible rather than silently truncated.
  final int malformedLines;

  /// Attributes from the `#EXTM3U` header line (e.g. `x-tvg-url`).
  final Map<String, String> playlistAttributes;

  Iterable<ParsedEntry> get channels =>
      entries.where((e) => e.kind == MediaKind.live);

  Iterable<ParsedEntry> get movies =>
      entries.where((e) => e.kind == MediaKind.movie);

  Iterable<ParsedEntry> get episodes =>
      entries.where((e) => e.kind == MediaKind.series);
}

/// Parses M3U / M3U8 playlists into structured entries.
///
/// Robustness notes — real provider lists break the format constantly:
///  * Attribute values may be single- or double-quoted, or bare.
///  * `#EXTINF` may be followed by comment lines before its URL.
///  * CRLF, BOM and stray blank lines are common.
///  * Some lists omit `#EXTM3U`; that is tolerated when entries parse.
///  * Duplicate URLs are collapsed, keeping the first occurrence.
class M3uParserService {
  const M3uParserService({
    LanguageClassifier languageClassifier = const LanguageClassifier(),
    CategoryClassifier categoryClassifier = const CategoryClassifier(),
  }) : _language = languageClassifier,
       _category = categoryClassifier;

  final LanguageClassifier _language;
  final CategoryClassifier _category;

  static const String _extM3u = '#EXTM3U';
  static const String _extInf = '#EXTINF:';
  static const String _extGrp = '#EXTGRP:';
  static const String _extVlcOpt = '#EXTVLCOPT:';
  static const String _extHttp = '#EXTHTTP:';

  /// `#EXTINF:-1 tvg-id="x" tvg-logo="y" group-title="z",Display Name`
  ///
  /// Group 1 is the duration, group 2 the attribute blob, group 3 the title.
  /// The title is everything after the *last* comma that is outside quotes,
  /// which is handled separately because titles legitimately contain commas.
  static final RegExp _extInfHeader = RegExp(r'^#EXTINF:\s*(-?\d+(?:\.\d+)?)');

  /// `key="value"`, `key='value'` or `key=value`.
  static final RegExp _attribute = RegExp(
    '''([A-Za-z0-9_-]+)\\s*=\\s*(?:"([^"]*)"|'([^']*)'|([^\\s,]+))''',
  );

  /// `S02E05`, `s2e5`, `2x05`, `T2 E5`, `Temporada 2 Capitulo 5`.
  static final List<RegExp> _episodePatterns = [
    RegExp(r'[sStT](\d{1,3})[\s._-]*[eExXcC](\d{1,4})'),
    RegExp(r'(?<![\dxX])(\d{1,3})[xX](\d{1,4})(?![\dxX])'),
    RegExp(
      r'temporada\s*(\d{1,3}).{0,12}?(?:cap[ií]tulo|episodio)\s*(\d{1,4})',
      caseSensitive: false,
    ),
    RegExp(
      r'season\s*(\d{1,3}).{0,12}?episode\s*(\d{1,4})',
      caseSensitive: false,
    ),
  ];

  /// `(2024)` or a bare ` 2024 ` token in a plausible film-year range.
  static final RegExp _yearPattern = RegExp(r'[\(\[\s](19[3-9]\d|20[0-4]\d)[\)\]\s]');

  /// Quality markers to strip from the display name and record separately.
  static const Map<String, StreamQuality> _qualityMarkers = {
    '4k': StreamQuality.uhd,
    'uhd': StreamQuality.uhd,
    '2160p': StreamQuality.uhd,
    'fhd': StreamQuality.fhd,
    '1080p': StreamQuality.fhd,
    'full hd': StreamQuality.fhd,
    'hd': StreamQuality.hd,
    '720p': StreamQuality.hd,
    'sd': StreamQuality.sd,
    '480p': StreamQuality.sd,
  };

  /// Extensions that mark a URL as an on-demand file rather than a live feed.
  static const Set<String> _vodExtensions = {
    'mp4',
    'mkv',
    'avi',
    'mov',
    'flv',
    'wmv',
    'm4v',
    'mpg',
    'mpeg',
    'webm',
  };

  /// Parses [content] into structured entries.
  ///
  /// Throws [ParseFailure] when the payload is empty, is clearly not an M3U,
  /// or yields no usable entry at all. Individual malformed entries are
  /// skipped and counted instead of aborting the whole import.
  M3uParseResult parse(String content) {
    if (content.trim().isEmpty) {
      throw const ParseFailure.empty();
    }

    final lines = _splitLines(content);
    if (lines.isEmpty) throw const ParseFailure.empty();

    final playlistAttributes = <String, String>{};
    var sawHeader = false;
    if (lines.first.toUpperCase().startsWith(_extM3u)) {
      sawHeader = true;
      playlistAttributes.addAll(_parseAttributes(lines.first));
    }

    final entries = <ParsedEntry>[];
    final seenUrls = <String>{};
    var malformed = 0;
    var sortIndex = 0;

    // State accumulated between an #EXTINF line and its URL line.
    String? pendingInf;
    String? pendingGroupOverride;
    var pendingHeaders = <String, String>{};

    for (final line in lines) {
      if (line.isEmpty) continue;

      if (line.startsWith('#')) {
        final upper = line.toUpperCase();
        if (upper.startsWith(_extInf)) {
          // Two #EXTINF in a row means the previous one never got a URL.
          if (pendingInf != null) malformed++;
          pendingInf = line;
          pendingGroupOverride = null;
          pendingHeaders = {};
        } else if (upper.startsWith(_extGrp)) {
          pendingGroupOverride = line.substring(_extGrp.length).trim();
        } else if (upper.startsWith(_extVlcOpt)) {
          final option = _parseVlcOption(line.substring(_extVlcOpt.length));
          if (option != null) pendingHeaders[option.$1] = option.$2;
        } else if (upper.startsWith(_extHttp)) {
          pendingHeaders.addAll(_parseExtHttp(line.substring(_extHttp.length)));
        }
        // Every other #-prefixed directive is a comment we can ignore.
        continue;
      }

      // A non-comment line is a URL.
      final url = line.trim();
      if (pendingInf == null) {
        // URL with no preceding #EXTINF — a bare playlist. Still playable.
        if (!_looksLikeUrl(url) || !seenUrls.add(url)) continue;
        entries.add(
          _buildEntry(
            rawTitle: _titleFromUrl(url),
            attributes: const {},
            durationSeconds: -1,
            url: url,
            groupOverride: null,
            headers: const {},
            sortIndex: sortIndex++,
          ),
        );
        continue;
      }

      final inf = pendingInf;
      pendingInf = null;

      if (!_looksLikeUrl(url)) {
        malformed++;
        continue;
      }
      if (!seenUrls.add(url)) continue;

      final parsed = _parseExtInf(inf);
      if (parsed == null) {
        malformed++;
        continue;
      }

      entries.add(
        _buildEntry(
          rawTitle: parsed.title,
          attributes: parsed.attributes,
          durationSeconds: parsed.duration,
          url: url,
          groupOverride: pendingGroupOverride,
          headers: pendingHeaders,
          sortIndex: sortIndex++,
        ),
      );
      pendingGroupOverride = null;
      pendingHeaders = {};
    }

    if (pendingInf != null) malformed++;

    if (entries.isEmpty) {
      throw sawHeader
          ? const ParseFailure.empty()
          : const ParseFailure.missingHeader();
    }

    return M3uParseResult(
      entries: entries,
      malformedLines: malformed,
      playlistAttributes: playlistAttributes,
    );
  }

  // --- Entry construction -------------------------------------------------

  ParsedEntry _buildEntry({
    required String rawTitle,
    required Map<String, String> attributes,
    required double durationSeconds,
    required String url,
    required String? groupOverride,
    required Map<String, String> headers,
    required int sortIndex,
  }) {
    final groupTitle = groupOverride?.isNotEmpty == true
        ? groupOverride
        : attributes['group-title'];

    final quality = _detectQuality(rawTitle, groupTitle);
    final cleanTitle = _cleanTitle(rawTitle);

    final tvgId = _nonEmpty(attributes['tvg-id']);
    final tvgName = _nonEmpty(attributes['tvg-name']);
    final logo = _nonEmpty(attributes['tvg-logo']) ?? _nonEmpty(attributes['logo']);

    final language = _language.classify(
      title: rawTitle,
      groupTitle: groupTitle,
      tvgId: tvgId,
      tvgLanguage: attributes['tvg-language'],
    );

    final category = _category.classify(groupTitle: groupTitle, name: cleanTitle);

    // Only a positive duration is meaningful; live entries carry -1.
    final duration = durationSeconds > 0
        ? Duration(milliseconds: (durationSeconds * 1000).round())
        : null;

    final episode = _detectEpisode(cleanTitle);
    final kind = _detectKind(
      url: url,
      groupTitle: groupTitle,
      duration: duration,
      hasEpisodeMarkers: episode != null,
    );

    return ParsedEntry(
      title: cleanTitle,
      url: url,
      kind: kind,
      category: category,
      language: language,
      sortIndex: sortIndex,
      tvgId: tvgId,
      tvgName: tvgName,
      logoUrl: logo,
      groupTitle: groupTitle,
      duration: duration,
      quality: quality,
      seriesTitle: kind == MediaKind.series
          ? (episode?.seriesTitle ?? cleanTitle)
          : null,
      seasonNumber: kind == MediaKind.series ? (episode?.season ?? 1) : null,
      episodeNumber: kind == MediaKind.series
          ? (episode?.episode ?? sortIndex + 1)
          : null,
      episodeTitle: kind == MediaKind.series
          ? (episode?.episodeTitle ?? cleanTitle)
          : null,
      year: _detectYear(rawTitle),
      headers: Map.unmodifiable(headers),
    );
  }

  /// Decides Live / Movie / Series for one entry.
  ///
  /// Signals, in order of reliability:
  ///  1. A `SxxExx` marker in the title → series.
  ///  2. A `/series/` or `/movie/` path segment (Xtream-style portals).
  ///  3. A file extension typical of VOD → movie.
  ///  4. A positive `#EXTINF` duration → VOD (live entries use -1).
  ///  5. The normalised group title mentioning series or films.
  MediaKind _detectKind({
    required String url,
    required String? groupTitle,
    required Duration? duration,
    required bool hasEpisodeMarkers,
  }) {
    if (hasEpisodeMarkers) return MediaKind.series;

    final lowerUrl = url.toLowerCase();
    if (lowerUrl.contains('/series/')) return MediaKind.series;
    if (lowerUrl.contains('/movie/') || lowerUrl.contains('/movies/')) {
      return MediaKind.movie;
    }

    final extension = _extensionOf(lowerUrl);
    if (extension != null && _vodExtensions.contains(extension)) {
      return MediaKind.movie;
    }

    final group = groupTitle == null
        ? ''
        : CategoryClassifier.normalize(groupTitle);

    // Note what is deliberately *not* here: a group title of "Series" does
    // not make an entry a series. Aggregators use it as a genre label on live
    // channels ("Classic;Comedy;Public;Series"), and trusting it filled the
    // VOD library with 29 phantom series on a country list that has none.
    // Genuine series are identified by an episode marker or a /series/ path,
    // both handled above.
    final groupSaysVod =
        group.contains('vod') ||
        group.contains('pelicula') ||
        group.contains('movie') ||
        group.contains('cine') ||
        group.contains('film');

    // A real runtime means the provider knows how long the asset is, which
    // only holds for on-demand files.
    if (duration != null && duration.inSeconds > 60) return MediaKind.movie;

    // A "Cine" group alone is not enough: live film channels ("Movistar
    // Estrenos") sit in exactly those groups. Require a file-like URL too.
    if (groupSaysVod && extension != null && extension != 'm3u8') {
      return MediaKind.movie;
    }

    return MediaKind.live;
  }

  ({String seriesTitle, int season, int episode, String episodeTitle})?
  _detectEpisode(String title) {
    for (final pattern in _episodePatterns) {
      final match = pattern.firstMatch(title);
      if (match == null) continue;

      final season = int.tryParse(match.group(1)!);
      final episode = int.tryParse(match.group(2)!);
      if (season == null || episode == null) continue;

      final before = title.substring(0, match.start);
      final after = title.substring(match.end);

      final seriesTitle = _trimSeparators(before);
      final episodeTitle = _trimSeparators(after);

      // "S01E01" with nothing before it is not a series we can name.
      if (seriesTitle.isEmpty) continue;

      return (
        seriesTitle: seriesTitle,
        season: season,
        episode: episode,
        episodeTitle: episodeTitle.isEmpty
            ? 'Episodio $episode'
            : episodeTitle,
      );
    }
    return null;
  }

  StreamQuality _detectQuality(String title, String? groupTitle) {
    final haystack = CategoryClassifier.normalize('$title ${groupTitle ?? ''}');
    // Longest markers first so "full hd" beats "hd" and "4k" beats nothing.
    final markers = _qualityMarkers.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final marker in markers) {
      if (RegExp('(^|\\s)${RegExp.escape(marker)}(\\s|\$)').hasMatch(haystack)) {
        return _qualityMarkers[marker]!;
      }
    }
    return StreamQuality.unknown;
  }

  int? _detectYear(String title) {
    final match = _yearPattern.firstMatch(' $title ');
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  /// Strips the quality/format noise providers append to display names.
  String _cleanTitle(String raw) {
    var title = raw.trim();
    // Leading country flags and bracketed tags: "🇪🇸 |ES| Canal" → "Canal".
    title = title.replaceAll(RegExp(r'^[\s\|\-–—:]+'), '');
    title = title.replaceAll(
      RegExp(r'\s*[\(\[]\s*(4K|UHD|FHD|HD|SD|1080p?|720p?|480p?|2160p?)\s*[\)\]]',
          caseSensitive: false),
      '',
    );
    title = title.replaceAll(
      RegExp(r'\s+(4K|UHD|FHD|SD|1080p|720p|480p|2160p)\s*$',
          caseSensitive: false),
      '',
    );
    title = title.replaceAll(RegExp(r'\s{2,}'), ' ');
    return title.trim().isEmpty ? raw.trim() : title.trim();
  }

  // --- Low-level line parsing --------------------------------------------

  ({String title, Map<String, String> attributes, double duration})?
  _parseExtInf(String line) {
    final header = _extInfHeader.firstMatch(line);
    if (header == null) return null;

    final duration = double.tryParse(header.group(1)!) ?? -1;

    // Everything after the duration: attributes, then a comma, then the title.
    final rest = line.substring(header.end);
    final commaIndex = _lastUnquotedComma(rest);

    final attributeBlob = commaIndex == -1 ? rest : rest.substring(0, commaIndex);
    final title = commaIndex == -1 ? '' : rest.substring(commaIndex + 1).trim();

    final attributes = _parseAttributes(attributeBlob);

    // A nameless entry falls back to tvg-name, then to a placeholder rather
    // than being dropped — the stream itself may still be fine.
    final resolvedTitle = title.isNotEmpty
        ? title
        : (attributes['tvg-name'] ?? attributes['tvg-id'] ?? 'Sin título');

    return (title: resolvedTitle, attributes: attributes, duration: duration);
  }

  /// Finds the comma that separates attributes from the display title.
  ///
  /// Titles routinely contain commas ("Solo, en casa"), and attribute values
  /// can too, so we scan for the first comma that is not inside quotes.
  static int _lastUnquotedComma(String input) {
    var quote = '';
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (quote.isNotEmpty) {
        if (char == quote) quote = '';
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        continue;
      }
      if (char == ',') return i;
    }
    return -1;
  }

  Map<String, String> _parseAttributes(String input) {
    final result = <String, String>{};
    for (final match in _attribute.allMatches(input)) {
      final key = match.group(1)!.toLowerCase();
      final value = match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
      if (value.isNotEmpty) result[key] = value.trim();
    }
    return result;
  }

  /// `#EXTVLCOPT:http-user-agent=VLC/3.0` → `('User-Agent', 'VLC/3.0')`.
  (String, String)? _parseVlcOption(String value) {
    final separator = value.indexOf('=');
    if (separator == -1) return null;
    final key = value.substring(0, separator).trim().toLowerCase();
    final content = value.substring(separator + 1).trim();
    if (content.isEmpty) return null;
    return switch (key) {
      'http-user-agent' => ('User-Agent', content),
      'http-referrer' || 'http-referer' => ('Referer', content),
      'http-cookie' => ('Cookie', content),
      _ => null,
    };
  }

  /// `#EXTHTTP:{"User-Agent":"x"}` — a JSON blob of headers. Parsed leniently
  /// with a regex so a malformed blob costs us nothing.
  Map<String, String> _parseExtHttp(String value) {
    final headers = <String, String>{};
    final pairs = RegExp(r'"([^"]+)"\s*:\s*"([^"]*)"').allMatches(value);
    for (final pair in pairs) {
      headers[pair.group(1)!] = pair.group(2)!;
    }
    return headers;
  }

  static List<String> _splitLines(String content) {
    // Strip a UTF-8 BOM, then split on any newline flavour.
    final withoutBom = content.startsWith('﻿')
        ? content.substring(1)
        : content;
    return withoutBom
        .split(RegExp(r'\r\n|\r|\n'))
        .map((line) => line.trim())
        .toList();
  }

  static bool _looksLikeUrl(String value) {
    if (value.isEmpty || value.startsWith('#')) return false;
    final lower = value.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('rtmp://') ||
        lower.startsWith('rtsp://') ||
        lower.startsWith('udp://') ||
        lower.startsWith('rtp://') ||
        lower.startsWith('file://') ||
        lower.startsWith('/') ||
        lower.contains('://');
  }

  static String? _extensionOf(String url) {
    final withoutQuery = url.split('?').first;
    final lastSegment = withoutQuery.split('/').last;
    final dot = lastSegment.lastIndexOf('.');
    if (dot == -1 || dot == lastSegment.length - 1) return null;
    return lastSegment.substring(dot + 1);
  }

  static String _titleFromUrl(String url) {
    final segment = url.split('?').first.split('/').last;
    if (segment.isEmpty) return url;
    final dot = segment.lastIndexOf('.');
    final name = dot == -1 ? segment : segment.substring(0, dot);
    return Uri.decodeComponent(name).replaceAll(RegExp(r'[._-]+'), ' ').trim();
  }

  static String _trimSeparators(String input) =>
      input.replaceAll(RegExp(r'^[\s\-–—_.:|]+|[\s\-–—_.:|]+$'), '').trim();

  static String? _nonEmpty(String? value) =>
      (value == null || value.trim().isEmpty) ? null : value.trim();
}
