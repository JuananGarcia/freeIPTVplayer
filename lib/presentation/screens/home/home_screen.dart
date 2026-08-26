import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/entities/progress_entity.dart';
import '../../providers/platform_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/vod_providers.dart';
import '../../shell/app_top_bar.dart';
import '../../widgets/carousel_row.dart';
import '../../widgets/media_cards.dart';
import '../../widgets/playlist_switcher.dart';
import 'home_view_model.dart';
import 'widgets/hero_carousel.dart';
import 'widgets/live_sports_row.dart';
import '../detail/detail_screen.dart';
import '../detail/detail_view_model.dart';

/// "Inicio": hero carousel, Continue Watching, and a recommended row.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final data = ref.watch(homeViewModelProvider);
    final gutter = gutterFor(mode);
    final compact = mode.isCompact;
    final tvMode = ref.watch(deviceClassProvider).isTv;
    // `app_shell.dart` forces the rail layout for a television regardless of
    // width (`usesRail = mode.usesRail || deviceClass.isTv`), so whether
    // `AppTopBar` is already on screen has to key off that exact signal, not
    // the raw `compact` breakpoint below — otherwise a narrow-but-forced-rail
    // television renders this header AND `_RailLayout`'s `AppTopBar` at once.
    // Content density (hero variant, card widths) stays on `compact` alone:
    // it exists to fit genuinely available pixels, and a ~640-690 dp
    // television still needs the denser layout — forcing it off overflows
    // `HeroCarousel`'s `_WideContent`, which assumes far more width.
    final usesRail = mode.usesRail || tvMode;

    if (data.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.cyan),
      );
    }

    return CustomScrollView(
      slivers: [
        // Mobile has no top bar, so the clock lives at the head of the scroll.
        if (!usesRail)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              MediaQuery.paddingOf(context).top + 18,
              gutter,
              0,
            ),
            sliver: const SliverToBoxAdapter(child: _CompactHeader()),
          ),

        // Continue watching leads the dashboard: an unfinished film or episode
        // is the single most likely reason the user reopened the app.
        if (data.continueWatching.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, compact ? 24 : 26, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Seguir viendo',
                titleSize: compact ? 16 : 22,
                trailing: '${data.continueWatching.length} sin terminar',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: CarouselRow(
              // The 3D cards need vertical room for their rotation.
              height: compact ? 190 : 250,
              padding: EdgeInsets.fromLTRB(gutter, 22, gutter, 12),
              gap: compact ? 22 : 34,
              tvMode: tvMode,
              itemCount: data.continueWatching.length,
              itemBuilder: (context, index) {
                final progress = data.continueWatching[index];
                return ResumeCard(
                  progress: progress,
                  width: compact ? 168 : 250,
                  spatial: !compact,
                  onTap: () => ref.resume(progress),
                  onRemove: () => ref
                      .read(progressRepositoryProvider)
                      .clearProgress(progress.kind, progress.itemId),
                );
              },
            ),
          ),
        ],

        if (data.heroSlides.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              data.continueWatching.isEmpty ? 22 : 30,
              gutter,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: HeroCarousel(
                slides: data.heroSlides,
                compact: compact,
                height: compact ? 338 : 360,
                onPlay: (slide) {
                  final media = slide.media;
                  if (media != null) ref.play(media);
                },
                onAddToList: (slide) => _addToList(context, ref, slide.media),
              ),
            ),
          ),

        SliverToBoxAdapter(
          child: LiveSportsRow(gutter: gutter, compact: compact),
        ),

        if (data.recommendations != null && !data.recommendations!.isEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 30, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: SectionHeader(
                title: data.recommendations!.title,
                titleSize: compact ? 16 : 22,
                trailing: data.recommendations!.countLabel,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _RecommendationRow(compact: compact, gutter: gutter),
          ),
        ],

        if (data.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyLibrary(),
          ),

        SliverToBoxAdapter(
          child: SizedBox(height: compact ? 20 : 60),
        ),
      ],
    );
  }

  void _addToList(BuildContext context, WidgetRef ref, PlayableMedia? media) {
    if (media == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    switch (media.kind) {
      case PlayableKind.movie:
        ref
            .read(vodRepositoryProvider)
            .setMovieFavorite(media.itemId, isFavorite: true);
      case PlayableKind.episode:
        final seriesId = media.seriesId;
        if (seriesId != null) {
          ref
              .read(vodRepositoryProvider)
              .setSeriesFavorite(seriesId, isFavorite: true);
        }
      case PlayableKind.channel:
        ref
            .read(channelRepositoryProvider)
            .setFavorite(media.itemId, isFavorite: true);
    }
    messenger?.showSnackBar(
      SnackBar(
        content: Text('«${media.title}» añadido a Mi lista'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _CompactHeader extends StatelessWidget {
  const _CompactHeader();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            LiveClock(timeSize: 34, stacked: true),
            SizedBox(height: 12),
            PlaylistSwitcher(compact: true),
          ],
        ),
      ),
      Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Text(
          'MR',
          style: AppType.body(
            size: 11,
            weight: FontWeight.w600,
            height: 1,
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
      ),
    ],
  );
}

class _RecommendationRow extends ConsumerWidget {
  const _RecommendationRow({required this.compact, required this.gutter});

  final bool compact;
  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(recommendationsProvider).valueOrNull;
    if (row == null || row.isEmpty) return const SizedBox.shrink();

    final posterWidth = compact ? 130.0 : 186.0;

    return CarouselRow(
      height: PosterCard.heightFor(context, posterWidth) + 28,
      padding: EdgeInsets.fromLTRB(gutter, 18, gutter, 10),
      gap: compact ? 14 : 20,
      tvMode: ref.watch(deviceClassProvider).isTv,
      itemCount: row.movies.length + row.series.length,
      itemBuilder: (context, index) {
        if (index < row.movies.length) {
          final movie = row.movies[index];
          return PosterCard.movie(
            movie,
            width: posterWidth,
            onTap: () => showDetail(context, MovieTarget(movie.id)),
          );
        }
        final series = row.series[index - row.movies.length];
        return PosterCard.series(
          series,
          width: posterWidth,
          onTap: () => showDetail(context, SeriesTarget(series.id)),
        );
      },
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.satellite_alt_rounded,
            size: 44,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 18),
          Text(
            'Tu lista está vacía',
            style: AppType.display(size: 22, weight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Text(
            'Añade una lista M3U desde Ajustes para empezar.',
            textAlign: TextAlign.center,
            style: AppType.body(color: AppColors.foregroundMuted),
          ),
        ],
      ),
    ),
  );
}
