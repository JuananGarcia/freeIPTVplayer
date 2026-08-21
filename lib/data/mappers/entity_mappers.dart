import 'dart:convert';

import '../../domain/entities/channel_entity.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';
import '../../domain/entities/movie_entity.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/entities/progress_entity.dart';
import '../../domain/entities/series_entity.dart';
import '../local/database.dart';

/// Row → entity conversions. Kept in one place so the persistence encoding
/// (enums as strings, durations as seconds, headers as JSON) is defined once.
extension PlaylistRowMapper on PlaylistRow {
  PlaylistEntity toEntity({
    int channelCount = 0,
    int movieCount = 0,
    int seriesCount = 0,
  }) => PlaylistEntity(
    id: id,
    name: name,
    sourceType: PlaylistSourceType.fromName(sourceType),
    source: source,
    createdAt: createdAt,
    updatedAt: updatedAt,
    channelCount: channelCount,
    movieCount: movieCount,
    seriesCount: seriesCount,
    lastError: lastError,
  );
}

extension ChannelRowMapper on ChannelRow {
  ChannelEntity toEntity() => ChannelEntity(
    id: id,
    playlistId: playlistId,
    name: name,
    url: url,
    category: MediaCategory.fromName(category),
    language: MediaLanguage.values.firstWhere(
      (l) => l.name == language,
      orElse: () => MediaLanguage.unknown,
    ),
    tvgId: tvgId,
    tvgName: tvgName,
    logoUrl: logoUrl,
    rawGroupTitle: groupTitle,
    quality: StreamQuality.fromName(quality),
    isFavorite: isFavorite,
    sortIndex: sortIndex,
    headers: decodeHeaders(headersJson),
  );
}

extension MovieRowMapper on MovieRow {
  MovieEntity toEntity() => MovieEntity(
    id: id,
    playlistId: playlistId,
    title: title,
    url: url,
    language: MediaLanguage.values.firstWhere(
      (l) => l.name == language,
      orElse: () => MediaLanguage.unknown,
    ),
    addedAt: addedAt,
    posterUrl: posterUrl,
    genre: genre,
    year: year,
    duration: durationSeconds == null
        ? null
        : Duration(seconds: durationSeconds!),
    plot: plot,
    rating: rating,
    rawGroupTitle: groupTitle,
    isFavorite: isFavorite,
    headers: decodeHeaders(headersJson),
  );
}

extension SeriesRowMapper on SeriesRow {
  SeriesEntity toEntity({List<SeasonEntity> seasons = const []}) =>
      SeriesEntity(
        id: id,
        playlistId: playlistId,
        title: title,
        language: MediaLanguage.values.firstWhere(
          (l) => l.name == language,
          orElse: () => MediaLanguage.unknown,
        ),
        addedAt: addedAt,
        seasons: seasons,
        posterUrl: posterUrl,
        genre: genre,
        year: year,
        plot: plot,
        rating: rating,
        rawGroupTitle: groupTitle,
        isFavorite: isFavorite,
      );
}

extension EpisodeRowMapper on EpisodeRow {
  EpisodeEntity toEntity() => EpisodeEntity(
    id: id,
    seriesId: seriesId,
    seasonNumber: seasonNumber,
    episodeNumber: episodeNumber,
    title: title,
    url: url,
    stillUrl: stillUrl,
    duration: durationSeconds == null
        ? null
        : Duration(seconds: durationSeconds!),
    plot: plot,
    headers: decodeHeaders(headersJson),
  );
}

extension ProgressRowMapper on ProgressRow {
  ProgressEntity toEntity() => ProgressEntity(
    id: id,
    kind: PlayableKind.fromName(kind),
    itemId: itemId,
    title: title,
    subtitle: subtitle,
    positionSeconds: positionSeconds,
    durationSeconds: durationSeconds,
    updatedAt: updatedAt,
    artworkUrl: artworkUrl,
    streamUrl: streamUrl,
    seriesId: seriesId,
  );
}

/// Groups a flat, ordered episode list into seasons.
List<SeasonEntity> groupEpisodesIntoSeasons(List<EpisodeEntity> episodes) {
  final bySeason = <int, List<EpisodeEntity>>{};
  for (final episode in episodes) {
    bySeason.putIfAbsent(episode.seasonNumber, () => []).add(episode);
  }
  final seasonNumbers = bySeason.keys.toList()..sort();
  return [
    for (final number in seasonNumbers)
      SeasonEntity(
        seasonNumber: number,
        episodes: bySeason[number]!
          ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber)),
      ),
  ];
}

/// Encodes stream headers for the `headersJson` columns.
String? encodeHeaders(Map<String, String> headers) =>
    headers.isEmpty ? null : jsonEncode(headers);

Map<String, String> decodeHeaders(String? json) {
  if (json == null || json.isEmpty) return const {};
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) return const {};
    return decoded.map((key, value) => MapEntry('$key', '$value'));
  } on FormatException {
    return const {};
  }
}
