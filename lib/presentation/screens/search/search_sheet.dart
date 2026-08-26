import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/artwork.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/focus_ring.dart';
import '../../../domain/entities/channel_entity.dart';
import '../../../domain/entities/movie_entity.dart';
import '../../../domain/entities/playable_media.dart';
import '../../../domain/entities/series_entity.dart';
import '../../../domain/repositories/channel_repository.dart';
import '../../providers/platform_providers.dart';
import '../../providers/playlist_providers.dart';
import '../../providers/repository_providers.dart';
import '../home/home_view_model.dart';
import '../detail/detail_screen.dart';
import '../detail/detail_view_model.dart';

/// Opens the global search overlay.
Future<void> showSearchSheet(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.7),
  builder: (context) => const SearchSheet(),
);

/// The debounced query driving all three result lists.
final searchQueryProvider = StateProvider.autoDispose<String>((ref) => '');

final _searchChannelsProvider = StreamProvider.autoDispose<List<ChannelEntity>>(
  (ref) {
    final query = ref.watch(searchQueryProvider);
    if (query.trim().length < 2) return Stream.value(const []);
    return ref
        .watch(channelRepositoryProvider)
        .watchChannels(
          ChannelQuery(
            playlistId: ref.watch(activePlaylistIdProvider),
            search: query,
          ),
        )
        .map((channels) => channels.take(20).toList());
  },
);

final _searchMoviesProvider = StreamProvider.autoDispose<List<MovieEntity>>((
  ref,
) {
  final query = ref.watch(searchQueryProvider);
  if (query.trim().length < 2) return Stream.value(const []);
  return ref
      .watch(vodRepositoryProvider)
      .watchMovies(
        playlistId: ref.watch(activePlaylistIdProvider),
        search: query,
        limit: 20,
      );
});

final _searchSeriesProvider = StreamProvider.autoDispose<List<SeriesEntity>>((
  ref,
) {
  final query = ref.watch(searchQueryProvider);
  if (query.trim().length < 2) return Stream.value(const []);
  return ref
      .watch(vodRepositoryProvider)
      .watchSeries(
        playlistId: ref.watch(activePlaylistIdProvider),
        search: query,
        limit: 20,
      );
});

/// Search across channels, films and series at once.
///
/// Shown via `showDialog` (see [showSearchSheet]), which — like any
/// `ModalRoute` — installs its own `FocusScope`, so no explicit one is
/// needed here to keep the D-pad from escaping to the shell behind it. The
/// query `TextField` autofocuses on desktop, where typing immediately is
/// clearly right. On a television it does not: a remote user has no keyboard
/// and must bring up an on-screen one, and — unlike `DefaultTextEditingShortcuts`
/// on desktop, which sits below `WidgetsApp`'s `Shortcuts` and so wins the
/// leaf-to-root key walk — the field would otherwise trap every D-pad arrow
/// as caret movement with no way back out except BACK. The close button
/// autofocuses instead, matching `AddPlaylistDialog`'s "first control gets a
/// deterministic landing spot" precedent.
class SearchSheet extends ConsumerStatefulWidget {
  const SearchSheet({super.key});

  @override
  ConsumerState<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends ConsumerState<SearchSheet> {
  final _controller = TextEditingController();
  final _closeFocusNode = FocusNode();
  // Target for `onSubmitted`: the D-pad's only way out of the text field
  // otherwise, since arrows are consumed as caret movement (see class doc).
  // Attached to whichever result row renders first.
  final _firstResultFocusNode = FocusNode();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _closeFocusNode.dispose();
    _firstResultFocusNode.dispose();
    super.dispose();
  }

  /// Debounced: a 100k-row LIKE on every keystroke would stutter the UI.
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) ref.read(searchQueryProvider.notifier).state = value;
    });
  }

  /// Moves the D-pad on from the text field: to the first result if the
  /// currently-shown list has one, otherwise to the close button — the only
  /// other reachable control while results are empty.
  void _onSubmitted(String value, {required bool hasResults}) {
    _debounce?.cancel();
    ref.read(searchQueryProvider.notifier).state = value;
    if (hasResults) {
      _firstResultFocusNode.requestFocus();
    } else {
      _closeFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final channels = ref.watch(_searchChannelsProvider).valueOrNull ?? const [];
    final movies = ref.watch(_searchMoviesProvider).valueOrNull ?? const [];
    final series = ref.watch(_searchSeriesProvider).valueOrNull ?? const [];
    final tvMode = ref.watch(deviceClassProvider).isTv;

    final total = channels.length + movies.length + series.length;
    final hasQuery = query.trim().length >= 2;

    // Whichever group renders first gets the row `onSubmitted` above sends
    // focus to.
    final firstGroupIsChannels = channels.isNotEmpty;
    final firstGroupIsMovies = !firstGroupIsChannels && movies.isNotEmpty;
    final firstGroupIsSeries =
        !firstGroupIsChannels && !firstGroupIsMovies && series.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
        child: GlassSurface(
          radius: AppRadius.bar,
          fill: const Color(0xFF101014).withValues(alpha: 0.95),
          borderColor: AppColors.borderStrong,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 14, 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        // See the class doc: clearly right on desktop, wrong
                        // on a television with no physical keyboard.
                        autofocus: !tvMode,
                        onChanged: _onChanged,
                        onSubmitted: (value) =>
                            _onSubmitted(value, hasResults: total > 0),
                        style: AppType.body(size: 17, height: 1.3),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          hintText: 'Buscar canales, películas y series…',
                          hintStyle: AppType.body(
                            size: 17,
                            height: 1.3,
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ),
                    if (hasQuery)
                      MonoLabel(
                        '$total',
                        size: 11,
                        color: AppColors.cyan.withValues(alpha: 0.8),
                      ),
                    IconButton(
                      focusNode: _closeFocusNode,
                      autofocus: tvMode,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.borderFaint),

              Flexible(
                child: !hasQuery
                    ? const _Hint()
                    : total == 0
                    ? const _NoResults()
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                        children: [
                          if (channels.isNotEmpty) ...[
                            const _GroupLabel('Canales'),
                            for (final (index, channel) in channels.indexed)
                              _ResultRow(
                                focusNode: firstGroupIsChannels && index == 0
                                    ? _firstResultFocusNode
                                    : null,
                                title: channel.name,
                                subtitle:
                                    channel.rawGroupTitle ??
                                    channel.category.label,
                                artworkUrl: channel.logoUrl,
                                trailing: channel.quality.label,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  ref.play(PlayableMedia.fromChannel(channel));
                                },
                              ),
                          ],
                          if (movies.isNotEmpty) ...[
                            const _GroupLabel('Películas'),
                            for (final (index, movie) in movies.indexed)
                              _ResultRow(
                                focusNode: firstGroupIsMovies && index == 0
                                    ? _firstResultFocusNode
                                    : null,
                                title: movie.title,
                                subtitle: movie.metaLine,
                                artworkUrl: movie.posterUrl,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  ref.play(PlayableMedia.fromMovie(movie));
                                },
                              ),
                          ],
                          if (series.isNotEmpty) ...[
                            const _GroupLabel('Series'),
                            for (final (index, item) in series.indexed)
                              _ResultRow(
                                focusNode: firstGroupIsSeries && index == 0
                                    ? _firstResultFocusNode
                                    : null,
                                title: item.title,
                                subtitle: item.metaLine,
                                artworkUrl: item.posterUrl,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  showDetail(context, SeriesTarget(item.id));
                                },
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
    child: MonoLabel(text, size: 10, letterSpacingEm: 0.2),
  );
}

class _ResultRow extends StatefulWidget {
  const _ResultRow({
    required this.title,
    required this.subtitle,
    required this.artworkUrl,
    required this.onTap,
    this.trailing,
    this.focusNode,
  });

  final String title;
  final String subtitle;
  final String? artworkUrl;
  final String? trailing;
  final VoidCallback onTap;

  /// Set only on the first row of the results list, so the text field's
  /// `onSubmitted` has somewhere deterministic to send focus.
  final FocusNode? focusNode;

  @override
  State<_ResultRow> createState() => _ResultRowState();
}

class _ResultRowState extends State<_ResultRow> {
  // Already a focus stop via `InkWell` below — this only observes it to
  // drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final subtitle = widget.subtitle;
    final artworkUrl = widget.artworkUrl;
    final trailing = widget.trailing;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: FocusRing(
        visible: _focused,
        radius: AppRadius.control,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            focusNode: widget.focusNode,
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Artwork(
                        url: artworkUrl,
                        seed: title,
                        decodeWidth: 38,
                        gradientOverlay: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.body(
                            size: 14.5,
                            weight: FontWeight.w500,
                            height: 1.25,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body(
                              size: 12,
                              height: 1.2,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    MonoLabel(
                      trailing,
                      size: 10,
                      color: AppColors.cyan.withValues(alpha: 0.7),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(48),
    child: Center(
      child: Text(
        'Escribe al menos dos letras para buscar en toda tu biblioteca.',
        textAlign: TextAlign.center,
        style: AppType.body(color: Colors.white.withValues(alpha: 0.35)),
      ),
    ),
  );
}

class _NoResults extends StatelessWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(48),
    child: Center(
      child: Text(
        'Nada coincide con esa búsqueda.',
        style: AppType.body(color: Colors.white.withValues(alpha: 0.4)),
      ),
    ),
  );
}
