import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/channel_entity.dart';
import '../../../domain/entities/movie_entity.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/entities/progress_entity.dart';
import '../../../domain/entities/series_entity.dart';
import '../../../domain/repositories/vod_repository.dart';
import '../../providers/channel_providers.dart';
import '../../providers/player_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/vod_providers.dart';
import '../../shell/navigation_provider.dart';

/// One slide of the home hero carousel.
class HeroSlide {
  const HeroSlide({
    required this.title,
    required this.meta,
    required this.description,
    required this.media,
    this.artworkUrl,
    this.isLive = false,
  });

  factory HeroSlide.fromMovie(MovieEntity movie) => HeroSlide(
    title: movie.title,
    meta: movie.metaLine.isEmpty ? 'PELÍCULA' : movie.metaLine,
    description: movie.plot ?? 'Disponible en tu biblioteca.',
    media: PlayableMedia.fromMovie(movie),
    artworkUrl: movie.posterUrl,
  );

  factory HeroSlide.fromSeries(SeriesEntity series) {
    final episode = series.firstEpisode;
    return HeroSlide(
      title: series.title,
      meta: series.metaLine.isEmpty ? 'SERIE' : series.metaLine,
      description: series.plot ?? 'Empieza por el primer episodio.',
      media: episode == null
          ? null
          : PlayableMedia.fromEpisode(episode, series: series),
      artworkUrl: series.posterUrl,
    );
  }

  factory HeroSlide.fromChannel(ChannelEntity channel) => HeroSlide(
    title: channel.name,
    meta: [
      channel.quality.label,
      channel.language.code,
      channel.rawGroupTitle ?? channel.category.label,
    ].join(' · '),
    description: 'Emisión en directo desde tu lista.',
    media: PlayableMedia.fromChannel(channel),
    artworkUrl: channel.logoUrl,
    isLive: true,
  );

  final String title;
  final String meta;
  final String description;

  /// Null when the item has nothing playable (a series with no episodes).
  final PlayableMedia? media;

  final String? artworkUrl;
  final bool isLive;
}

/// Everything the home screen renders, resolved into one value so the widget
/// tree does not have to juggle four independent async states.
class HomeViewData {
  const HomeViewData({
    required this.heroSlides,
    required this.continueWatching,
    required this.recommendations,
    required this.isLoading,
  });

  final List<HeroSlide> heroSlides;
  final List<ProgressEntity> continueWatching;
  final VodRow? recommendations;
  final bool isLoading;

  bool get isEmpty =>
      heroSlides.isEmpty &&
      continueWatching.isEmpty &&
      (recommendations?.isEmpty ?? true);
}

/// Composes the home screen's data.
///
/// The hero prefers VOD (it has artwork and a synopsis) and falls back to the
/// first live channels, so a channels-only playlist still gets a hero.
final homeViewModelProvider = Provider<HomeViewData>((ref) {
  final recommendations = ref.watch(recommendationsProvider);
  final resume = ref.watch(continueWatchingProvider);
  // Only a few are ever used, so only a few are fetched.
  final channels = ref.watch(topChannelsProvider(3));

  final row = recommendations.valueOrNull;
  final slides = <HeroSlide>[
    if (row != null) ...[
      for (final movie in row.movies.take(2)) HeroSlide.fromMovie(movie),
      for (final series in row.series.take(1)) HeroSlide.fromSeries(series),
    ],
  ];

  if (slides.length < 3) {
    final liveChannels = channels.valueOrNull ?? const <ChannelEntity>[];
    for (final channel in liveChannels.take(3 - slides.length)) {
      slides.add(HeroSlide.fromChannel(channel));
    }
  }

  return HomeViewData(
    heroSlides: slides.take(3).toList(),
    continueWatching: resume.valueOrNull ?? const [],
    recommendations: row,
    isLoading:
        recommendations.isLoading && resume.isLoading && channels.isLoading,
  );
});

/// Shared playback entry point.
///
/// Every "play" affordance in the app funnels through here so that opening
/// the player and showing it are never out of step.
extension PlaybackLauncher on WidgetRef {
  Future<void> play(PlayableMedia media) async {
    read(playerVisibleProvider.notifier).show();
    await read(playerControllerProvider.notifier).open(media);
  }

  /// Resumes a "Continuar viendo" row, re-resolving the item when the stored
  /// URL is missing (an older row, or one written before a re-import).
  Future<void> resume(ProgressEntity progress) async {
    final direct = read(resumeMediaProvider(progress));
    if (direct != null) return play(direct);

    final vod = read(vodRepositoryProvider);
    switch (progress.kind) {
      case PlayableKind.movie:
        final movie = await vod.getMovie(progress.itemId);
        if (movie != null) {
          await play(PlayableMedia.fromMovie(movie, startAt: progress.position));
        }
      case PlayableKind.episode:
        final seriesId = progress.seriesId;
        if (seriesId == null) return;
        final series = await vod.getSeriesWithEpisodes(seriesId);
        final episode = await vod.getEpisode(progress.itemId);
        if (series != null && episode != null) {
          await play(
            PlayableMedia.fromEpisode(
              episode,
              series: series,
              startAt: progress.position,
            ),
          );
        }
      case PlayableKind.channel:
        final channel = await read(
          channelRepositoryProvider,
        ).getChannel(progress.itemId);
        if (channel != null) await play(PlayableMedia.fromChannel(channel));
    }
  }
}
