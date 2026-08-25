import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../domain/entities/channel_entity.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/repositories/channel_repository.dart';
import '../../providers/platform_providers.dart';
import '../../providers/playlist_providers.dart';
import '../../providers/repository_providers.dart';
import '../../providers/vod_providers.dart';
import '../../widgets/carousel_row.dart';
import '../../widgets/media_cards.dart';
import '../channels/widgets/channel_row.dart';
import '../home/home_view_model.dart';
import '../detail/detail_screen.dart';
import '../detail/detail_view_model.dart';

/// Favourite channels, films and series, gathered from all three libraries.
final favoriteChannelsProvider = StreamProvider<List<ChannelEntity>>((ref) {
  return ref
      .watch(channelRepositoryProvider)
      .watchChannels(
        ChannelQuery(
          playlistId: ref.watch(activePlaylistIdProvider),
          favoritesOnly: true,
        ),
      );
});

/// "Mi lista".
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final gutter = gutterFor(mode);
    final compact = mode.isCompact;

    final channels = ref.watch(favoriteChannelsProvider).valueOrNull ?? const [];
    final movies = (ref.watch(vodRowsProvider).valueOrNull ?? const [])
        .expand((row) => row.movies)
        .where((movie) => movie.isFavorite)
        .toSet()
        .toList();
    final series = (ref.watch(vodRowsProvider).valueOrNull ?? const [])
        .expand((row) => row.series)
        .where((item) => item.isFavorite)
        .toSet()
        .toList();

    final isEmpty = channels.isEmpty && movies.isEmpty && series.isEmpty;
    final posterWidth = compact ? 130.0 : 186.0;
    final tvMode = ref.watch(deviceClassProvider).isTv;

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
            child: Text(
              'Mi lista',
              style: AppType.display(size: 30, letterSpacingEm: -0.032),
            ),
          ),
        ),

        if (isEmpty)
          const SliverFillRemaining(hasScrollBody: false, child: _Empty()),

        if (movies.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 30, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Películas guardadas',
                titleSize: 17,
                trailing: '${movies.length}',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: CarouselRow(
              height: PosterCard.heightFor(context, posterWidth) + 28,
              padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 10),
              gap: compact ? 14 : 20,
              tvMode: tvMode,
              itemCount: movies.length,
              itemBuilder: (context, index) => PosterCard.movie(
                movies[index],
                width: posterWidth,
                onTap: () => ref.play(PlayableMedia.fromMovie(movies[index])),
              ),
            ),
          ),
        ],

        if (series.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Series guardadas',
                titleSize: 17,
                trailing: '${series.length}',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: CarouselRow(
              height: PosterCard.heightFor(context, posterWidth) + 28,
              padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 10),
              gap: compact ? 14 : 20,
              tvMode: tvMode,
              itemCount: series.length,
              itemBuilder: (context, index) => PosterCard.series(
                series[index],
                width: posterWidth,
                onTap: () =>
                    showDetail(context, SeriesTarget(series[index].id)),
              ),
            ),
          ),
        ],

        if (channels.isNotEmpty) ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Canales guardados',
                titleSize: 17,
                trailing: '${channels.length}',
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 30),
            sliver: SliverToBoxAdapter(
              child: PanelSurface(
                child: Column(
                  children: [
                    for (final channel in channels)
                      ChannelListRow(
                        channel: channel,
                        compact: compact,
                        onPlay: () =>
                            ref.play(PlayableMedia.fromChannel(channel)),
                        onToggleFavorite: () => ref
                            .read(channelRepositoryProvider)
                            .setFavorite(channel.id, isFavorite: false),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],

        SliverToBoxAdapter(child: SizedBox(height: compact ? 20 : 50)),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bookmark_border_rounded,
            size: 42,
            color: Colors.white.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 18),
          Text(
            'Tu lista está vacía',
            style: AppType.display(size: 22, weight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Text(
            'Guarda canales, películas y series con el icono de marcador '
            'para tenerlos siempre a mano.',
            textAlign: TextAlign.center,
            style: AppType.body(color: AppColors.foregroundMuted),
          ),
        ],
      ),
    ),
  );
}
