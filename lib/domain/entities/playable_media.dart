import 'package:equatable/equatable.dart';

import 'channel_entity.dart';
import 'movie_entity.dart';
import 'progress_entity.dart';
import 'series_entity.dart';

/// Everything the player needs, independent of where the item came from.
///
/// Screens build one of these and hand it to the player; the player never
/// reaches back into channel/VOD repositories.
class PlayableMedia extends Equatable {
  const PlayableMedia({
    required this.kind,
    required this.itemId,
    required this.title,
    required this.url,
    this.subtitle,
    this.artworkUrl,
    this.isLive = false,
    this.startAt = Duration.zero,
    this.seriesId,
    this.qualityLabel,
    this.languageLabel,
    this.headers = const {},
  });

  factory PlayableMedia.fromChannel(ChannelEntity channel) => PlayableMedia(
    kind: PlayableKind.channel,
    itemId: channel.id,
    title: channel.name,
    subtitle: channel.rawGroupTitle,
    url: channel.url,
    artworkUrl: channel.logoUrl,
    isLive: true,
    qualityLabel: channel.quality.label,
    languageLabel: channel.language.code,
    headers: channel.headers,
  );

  factory PlayableMedia.fromMovie(MovieEntity movie, {Duration? startAt}) =>
      PlayableMedia(
        kind: PlayableKind.movie,
        itemId: movie.id,
        title: movie.title,
        subtitle: movie.metaLine,
        url: movie.url,
        artworkUrl: movie.posterUrl,
        startAt: startAt ?? Duration.zero,
        languageLabel: movie.language.code,
        headers: movie.headers,
      );

  factory PlayableMedia.fromEpisode(
    EpisodeEntity episode, {
    required SeriesEntity series,
    Duration? startAt,
  }) => PlayableMedia(
    kind: PlayableKind.episode,
    itemId: episode.id,
    title: series.title,
    subtitle: '${episode.shortLabel} — ${episode.title}',
    url: episode.url,
    artworkUrl: episode.stillUrl ?? series.posterUrl,
    startAt: startAt ?? Duration.zero,
    seriesId: series.id,
    languageLabel: series.language.code,
    headers: episode.headers,
  );

  final PlayableKind kind;
  final int itemId;
  final String title;
  final String? subtitle;
  final String url;
  final String? artworkUrl;

  /// Live streams have no seekable duration and are never resumed.
  final bool isLive;

  /// Resume point applied once the media is opened.
  final Duration startAt;

  final int? seriesId;
  final String? qualityLabel;
  final String? languageLabel;

  /// HTTP headers the stream needs. Passed straight to the playback engine;
  /// without them protected portals answer 403.
  final Map<String, String> headers;

  @override
  List<Object?> get props => [
    kind,
    itemId,
    title,
    subtitle,
    url,
    artworkUrl,
    isLive,
    startAt,
    seriesId,
    qualityLabel,
    languageLabel,
    headers,
  ];
}
