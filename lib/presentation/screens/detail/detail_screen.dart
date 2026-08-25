import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/artwork.dart';
import '../../../core/widgets/progress_bar.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/focus_ring.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/entities/progress_entity.dart';
import '../../../domain/entities/series_entity.dart';
import '../../providers/repository_providers.dart';
import '../../providers/vod_providers.dart';
import '../home/home_view_model.dart';
import 'detail_view_model.dart';

/// Opens the full detail page for a movie or series.
Future<void> showDetail(BuildContext context, DetailTarget target) =>
    Navigator.of(context).push<void>(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.55),
        transitionDuration: AppMotion.normal,
        pageBuilder: (context, animation, _) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.02), end: Offset.zero)
                .animate(
                  CurvedAnimation(parent: animation, curve: AppMotion.spatial),
                ),
            child: DetailScreen(target: target),
          ),
        ),
      ),
    );

/// A full page of metadata for one title, with playback as the primary action.
///
/// Replaces the old "tap a poster and it starts playing" behaviour: a user
/// browsing a 10 000-title VOD library needs to read the synopsis, check the
/// runtime and pick an episode before committing.
class DetailScreen extends ConsumerWidget {
  const DetailScreen({required this.target, super.key});

  final DetailTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(detailProvider(target));
    final compact = Breakpoints.of(context).isCompact;

    return Scaffold(
      backgroundColor: AppColors.canvas.withValues(alpha: 0.97),
      body: detail.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.cyan),
        ),
        error: (error, _) => _Message(text: 'No se pudo cargar: $error'),
        data: (data) => data == null
            ? const _Message(text: 'Este título ya no está en tu biblioteca.')
            : _Body(data: data, target: target, compact: compact),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({
    required this.data,
    required this.target,
    required this.compact,
  });

  final DetailData data;
  final DetailTarget target;
  final bool compact;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  int _seasonIndex = 0;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final compact = widget.compact;
    final gutter = compact ? 20.0 : 48.0;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _Backdrop(
            data: data,
            compact: compact,
            gutter: gutter,
            onPlay: _play,
            onToggleFavorite: _toggleFavorite,
            onClose: () => Navigator.of(context).maybePop(),
          ),
        ),

        if (data.plot != null && data.plot!.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 28, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MonoLabel('Sinopsis', size: 10, letterSpacingEm: 0.2),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Text(
                      data.plot!,
                      style: AppType.body(
                        size: 15,
                        color: AppColors.foregroundMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (data.isSeries)
          ..._seasonSlivers(data.series!, gutter)
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 30, gutter, 0),
            sliver: SliverToBoxAdapter(child: _TechnicalSheet(data: data)),
          ),

        SliverToBoxAdapter(child: SizedBox(height: compact ? 40 : 70)),
      ],
    );
  }

  List<Widget> _seasonSlivers(SeriesEntity series, double gutter) {
    final index = _seasonIndex.clamp(
      0,
      series.seasons.isEmpty ? 0 : series.seasons.length - 1,
    );
    final season = series.seasons.elementAtOrNull(index);

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, 34, gutter, 0),
        sliver: SliverToBoxAdapter(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Capítulos',
                style: AppType.display(
                  size: 20,
                  weight: FontWeight.w500,
                  letterSpacingEm: -0.02,
                ),
              ),
              const SizedBox(width: 12),
              MonoLabel('${series.episodeCount} en total', size: 10),
            ],
          ),
        ),
      ),

      if (series.seasons.length > 1)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 0),
              itemCount: series.seasons.length,
              separatorBuilder: (context, _) => const SizedBox(width: 9),
              itemBuilder: (context, i) => FilterPill(
                label: 'Temporada ${series.seasons[i].seasonNumber}',
                count: series.seasons[i].episodeCount,
                selected: i == index,
                onTap: () => setState(() => _seasonIndex = i),
              ),
            ),
          ),
        ),

      SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 0),
        sliver: season == null || season.episodes.isEmpty
            ? const SliverToBoxAdapter(
                child: _Message(text: 'Esta temporada no tiene capítulos.'),
              )
            : SliverList.builder(
                itemCount: season.episodes.length,
                itemBuilder: (context, i) => _EpisodeRow(
                  episode: season.episodes[i],
                  series: series,
                  onPlay: (episode, startAt) {
                    Navigator.of(context).maybePop();
                    ref.play(
                      PlayableMedia.fromEpisode(
                        episode,
                        series: series,
                        startAt: startAt,
                      ),
                    );
                  },
                ),
              ),
      ),
    ];
  }

  void _play({required bool fromStart}) {
    final data = widget.data;
    final startAt = fromStart ? Duration.zero : data.resumeAt;

    final PlayableMedia? media;
    if (data.movie != null) {
      media = PlayableMedia.fromMovie(data.movie!, startAt: startAt);
    } else {
      final series = data.series!;
      // Resume the episode the user was on, else start the series.
      final resumeId = data.progress?.itemId;
      final episode = resumeId == null || fromStart
          ? series.firstEpisode
          : [
                  for (final s in series.seasons) ...s.episodes,
                ].where((e) => e.id == resumeId).firstOrNull ??
                series.firstEpisode;
      media = episode == null
          ? null
          : PlayableMedia.fromEpisode(
              episode,
              series: series,
              startAt: startAt,
            );
    }

    if (media == null) return;
    Navigator.of(context).maybePop();
    ref.play(media);
  }

  Future<void> _toggleFavorite() async {
    final data = widget.data;
    final vod = ref.read(vodRepositoryProvider);
    if (data.movie != null) {
      await vod.setMovieFavorite(
        data.movie!.id,
        isFavorite: !data.movie!.isFavorite,
      );
    } else if (data.series != null) {
      await vod.setSeriesFavorite(
        data.series!.id,
        isFavorite: !data.series!.isFavorite,
      );
    }
    ref.invalidate(detailProvider(widget.target));
  }
}

/// Full-bleed key art with the title block layered over it.
class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.data,
    required this.compact,
    required this.gutter,
    required this.onPlay,
    required this.onToggleFavorite,
    required this.onClose,
  });

  final DetailData data;
  final bool compact;
  final double gutter;
  final void Function({required bool fromStart}) onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 420.0 : 480.0;

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Artwork(
            url: data.artworkUrl,
            seed: data.title,
            placeholderLabel: '[ key art ]',
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppColors.canvas,
                  AppColors.canvas.withValues(alpha: 0.55),
                  AppColors.canvas.withValues(alpha: 0.25),
                ],
                stops: const [0.02, 0.55, 1.0],
              ),
            ),
          ),

          Positioned(
            left: gutter,
            right: gutter,
            bottom: 26,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display(
                    size: compact ? 32 : 48,
                    letterSpacingEm: -0.036,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final chip in data.metaChips) _MetaChip(text: chip),
                  ],
                ),
                if (data.canResume) ...[
                  const SizedBox(height: 16),
                  _ResumeBar(progress: data.progress!, compact: compact),
                ],
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AmberButton(
                      label: data.canResume ? 'Reanudar' : 'Reproducir',
                      onPressed: () => onPlay(fromStart: false),
                    ),
                    if (data.canResume)
                      GhostButton(
                        label: 'Desde el principio',
                        icon: Icons.restart_alt_rounded,
                        onPressed: () => onPlay(fromStart: true),
                      ),
                    GhostButton(
                      label: data.isFavorite ? 'En Mi lista' : 'Mi lista',
                      icon: data.isFavorite
                          ? Icons.check_rounded
                          : Icons.add_rounded,
                      onPressed: onToggleFavorite,
                    ),
                  ],
                ),
              ],
            ),
          ),

          Positioned(
            left: gutter,
            top: MediaQuery.paddingOf(context).top + 18,
            child: GlassIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              tooltip: 'Volver',
              onPressed: onClose,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppColors.borderSubtle),
    ),
    child: Text(
      text.toUpperCase(),
      style: AppType.mono(
        size: 10,
        letterSpacingEm: 0.14,
        color: Colors.white.withValues(alpha: 0.72),
      ),
    ),
  );
}

class _ResumeBar extends StatelessWidget {
  const _ResumeBar({required this.progress, required this.compact});

  final ProgressEntity progress;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: compact ? 160 : 240,
        child: ProgressStripe(fraction: progress.fraction, height: 4),
      ),
      const SizedBox(width: 12),
      MonoLabel(
        '${progress.remainingLabel} restantes',
        size: 10,
        color: Colors.white.withValues(alpha: 0.5),
      ),
    ],
  );
}

/// Year / runtime / genre / language laid out as a definition list.
class _TechnicalSheet extends StatelessWidget {
  const _TechnicalSheet({required this.data});

  final DetailData data;

  @override
  Widget build(BuildContext context) {
    final movie = data.movie;
    if (movie == null) return const SizedBox.shrink();

    final rows = <(String, String)>[
      if (movie.year != null) ('Año', '${movie.year}'),
      if (movie.genre != null && movie.genre!.isNotEmpty)
        ('Género', movie.genre!),
      ('Idioma', movie.language.label),
      if (movie.duration != null)
        ('Duración', '${movie.duration!.inMinutes} minutos'),
      if (movie.rawGroupTitle != null) ('Grupo', movie.rawGroupTitle!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MonoLabel('Ficha técnica', size: 10, letterSpacingEm: 0.2),
        const SizedBox(height: 14),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    label,
                    style: AppType.body(
                      size: 13,
                      color: AppColors.foregroundFaint,
                    ),
                  ),
                ),
                Expanded(child: Text(value, style: AppType.body(size: 13))),
              ],
            ),
          ),
      ],
    );
  }
}

class _EpisodeRow extends ConsumerStatefulWidget {
  const _EpisodeRow({
    required this.episode,
    required this.series,
    required this.onPlay,
  });

  final EpisodeEntity episode;
  final SeriesEntity series;
  final void Function(EpisodeEntity, Duration?) onPlay;

  @override
  ConsumerState<_EpisodeRow> createState() => _EpisodeRowState();
}

class _EpisodeRowState extends ConsumerState<_EpisodeRow> {
  // The row is already a focus stop via `InkWell` below — this only
  // observes it to drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final episode = widget.episode;
    final series = widget.series;
    final entry = ref
        .watch(continueWatchingProvider)
        .valueOrNull
        ?.where((p) => p.kind == PlayableKind.episode && p.itemId == episode.id)
        .firstOrNull;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) {
          if (value != _focused) setState(() => _focused = value);
        },
        child: FocusRing(
          visible: _focused,
          radius: AppRadius.card,
          child: Material(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => widget.onPlay(episode, entry?.position),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 128,
                        height: 72,
                        child: Artwork(
                          url: episode.stillUrl,
                          seed: '${series.title}${episode.id}',
                          decodeWidth: 128,
                          placeholderLabel: '[ 16:9 ]',
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              MonoLabel(
                                episode.shortLabel,
                                size: 9.5,
                                color: AppColors.cyan.withValues(alpha: 0.8),
                              ),
                              if (episode.duration != null) ...[
                                const SizedBox(width: 10),
                                MonoLabel(
                                  '${episode.duration!.inMinutes} min',
                                  size: 9.5,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            episode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body(
                              size: 15,
                              weight: FontWeight.w500,
                              height: 1.2,
                            ),
                          ),
                          if (episode.plot != null) ...[
                            const SizedBox(height: 5),
                            Text(
                              episode.plot!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(
                                size: 12.5,
                                color: AppColors.foregroundFaint,
                              ),
                            ),
                          ],
                          if (entry != null) ...[
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                SizedBox(
                                  width: 150,
                                  child: ProgressStripe(
                                    fraction: entry.fraction,
                                    height: 3,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                MonoLabel(
                                  '${entry.remainingLabel} restantes',
                                  size: 9,
                                  color: Colors.white.withValues(alpha: 0.4),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Decorative echo of the row's own `InkWell` action — the
                    // row itself is already the focus stop.
                    ExcludeFocus(
                      child: AmberPlayChip(
                        size: 34,
                        onPressed: () =>
                            widget.onPlay(episode, entry?.position),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(40),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppType.body(color: AppColors.foregroundMuted),
      ),
    ),
  );
}
