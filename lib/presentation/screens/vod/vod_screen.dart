import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../domain/entities/movie_entity.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/entities/series_entity.dart';
import '../../../domain/repositories/vod_repository.dart';
import '../../providers/platform_providers.dart';
import '../../providers/vod_providers.dart';
import '../../widgets/carousel_row.dart';
import '../../widgets/media_cards.dart';
import '../home/home_view_model.dart';
import '../detail/detail_screen.dart';
import '../detail/detail_view_model.dart';

/// "Películas y series": stacked carousels, each opening with a wide lead
/// card followed by 2:3 posters — the design's VOD artboard.
class VodScreen extends ConsumerWidget {
  const VodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final gutter = gutterFor(mode);
    // `app_shell.dart` forces the rail layout for a television regardless of
    // width, so this screen's compact branch has to agree with that signal
    // too: at a narrow-but-forced-rail width, `mode.isCompact` alone would
    // drop the `LeadCard` entirely (`hasLead` below) and show a touch-only
    // "Toca para ver los detalles" hint to a remote user.
    final compact = mode.isCompact && !ref.watch(deviceClassProvider).isTv;
    final rows = ref.watch(vodRowsProvider);

    return rows.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.cyan),
      ),
      error: (error, _) => _VodError(message: '$error'),
      data: (data) {
        if (data.isEmpty) return const _NoVod();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                compact ? MediaQuery.paddingOf(context).top + 18 : 26,
                gutter,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      compact ? 'Cine' : 'Películas y series',
                      style: AppType.display(
                        size: 30,
                        letterSpacingEm: -0.03,
                      ),
                    ),
                    if (compact) ...[
                      const SizedBox(height: 6),
                      MonoLabel('Toca para ver los detalles', size: 10),
                    ],
                  ],
                ),
              ),
            ),

            for (final row in data)
              SliverToBoxAdapter(
                child: _VodRowSection(
                  row: row,
                  gutter: gutter,
                  compact: compact,
                ),
              ),

            SliverToBoxAdapter(child: SizedBox(height: compact ? 20 : 50)),
          ],
        );
      },
    );
  }
}

class _VodRowSection extends ConsumerWidget {
  const _VodRowSection({
    required this.row,
    required this.gutter,
    required this.compact,
  });

  final VodRow row;
  final double gutter;
  final bool compact;

  /// Matches the CarouselRow padding below, so the height maths stays honest.
  static const double _rowVerticalPadding = 14 + 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The lead card takes the first item; the rest become posters.
    final leadMovie = row.movies.firstOrNull;
    final leadSeries = leadMovie == null ? row.series.firstOrNull : null;

    final posterWidth = compact ? 130.0 : 186.0;
    final hasLead = !compact && (leadMovie != null || leadSeries != null);

    // One flat, typed list so the builder never has to guess what an index
    // refers to.
    final posters = <VodPoster>[
      for (final movie in leadMovie == null ? row.movies : row.movies.skip(1))
        VodPoster.movie(movie),
      for (final series
          in leadSeries == null ? row.series : row.series.skip(1))
        VodPoster.series(series),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: SectionHeader(
              title: row.title,
              titleSize: compact ? 16 : 17,
              trailing: row.countLabel,
            ),
          ),
          const SizedBox(height: 4),
          CarouselRow(
            // A row mixes a lead card with posters, so it has to clear the
            // taller of the two — posters win once their caption is counted.
            height:
                math.max(
                  hasLead ? LeadCard.height : 0,
                  PosterCard.heightFor(context, posterWidth),
                ) +
                _rowVerticalPadding,
            padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 12),
            gap: compact ? 14 : 20,
            tvMode: ref.watch(deviceClassProvider).isTv,
            itemCount: (hasLead ? 1 : 0) + posters.length,
            itemBuilder: (context, index) {
              if (hasLead && index == 0) {
                if (leadMovie != null) {
                  return LeadCard(
                    title: leadMovie.title,
                    meta: leadMovie.metaLine.isEmpty
                        ? 'PELÍCULA'
                        : leadMovie.metaLine,
                    synopsis: leadMovie.plot,
                    artworkUrl: leadMovie.posterUrl,
                    onPlay: () =>
                        ref.play(PlayableMedia.fromMovie(leadMovie)),
                    onDetails: () =>
                        ref.play(PlayableMedia.fromMovie(leadMovie)),
                  );
                }
                final series = leadSeries!;
                return LeadCard(
                  title: series.title,
                  meta: series.metaLine.isEmpty ? 'SERIE' : series.metaLine,
                  synopsis: series.plot,
                  artworkUrl: series.posterUrl,
                  onPlay: () {
                    final episode = series.firstEpisode;
                    if (episode != null && episode.id != -1) {
                      ref.play(
                        PlayableMedia.fromEpisode(episode, series: series),
                      );
                    } else {
                      showDetail(context, SeriesTarget(series.id));
                    }
                  },
                  onDetails: () =>
                      showDetail(context, SeriesTarget(series.id)),
                );
              }

              final poster = posters[index - (hasLead ? 1 : 0)];
              return switch (poster) {
                MoviePoster(:final movie) => PosterCard.movie(
                  movie,
                  width: posterWidth,
                  onTap: () => showDetail(context, MovieTarget(movie.id)),
                ),
                SeriesPoster(:final series) => PosterCard.series(
                  series,
                  width: posterWidth,
                  onTap: () => showDetail(context, SeriesTarget(series.id)),
                ),
              };
            },
          ),
        ],
      ),
    );
  }
}

class _NoVod extends StatelessWidget {
  const _NoVod();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.movie_filter_outlined,
            size: 42,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 18),
          Text(
            'Sin películas ni series',
            style: AppType.display(size: 22, weight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Text(
            'Tus listas actuales solo contienen canales en directo. '
            'Las listas con VOD aparecerán aquí automáticamente.',
            textAlign: TextAlign.center,
            style: AppType.body(color: AppColors.foregroundMuted),
          ),
        ],
      ),
    ),
  );
}

class _VodError extends StatelessWidget {
  const _VodError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 34,
            color: AppColors.amberDeep,
          ),
          const SizedBox(height: 14),
          Text(
            'No se pudo cargar la videoteca',
            style: AppType.body(size: 15, weight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppType.body(size: 13, color: AppColors.foregroundFaint),
          ),
        ],
      ),
    ),
  );
}

/// A poster slot in a VOD row — either a film or a series.
///
/// Modelled as a sealed union rather than a shared supertype because films
/// and series open different things: a film plays, a series opens its
/// season/episode sheet.
sealed class VodPoster {
  const VodPoster();

  const factory VodPoster.movie(MovieEntity movie) = MoviePoster;

  const factory VodPoster.series(SeriesEntity series) = SeriesPoster;
}

class MoviePoster extends VodPoster {
  const MoviePoster(this.movie);

  final MovieEntity movie;
}

class SeriesPoster extends VodPoster {
  const SeriesPoster(this.series);

  final SeriesEntity series;
}
