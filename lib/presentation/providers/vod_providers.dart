import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/progress_entity.dart';
import '../../domain/entities/series_entity.dart';
import '../../domain/repositories/vod_repository.dart';
import 'playlist_providers.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// Rows for the "Películas y series" screen.
final vodRowsProvider = StreamProvider<List<VodRow>>((ref) {
  return ref
      .watch(vodRepositoryProvider)
      .watchVodRows(
        playlistId: ref.watch(activePlaylistIdProvider),
        preferredLanguage: ref.watch(
          settingsProvider.select((s) => s.preferredContentLanguage),
        ),
      );
});

/// The recommendation row alone, used on the home screen.
final recommendationsProvider = FutureProvider<VodRow>((ref) {
  // Recompute whenever watch history changes.
  ref.watch(continueWatchingProvider);
  return ref
      .watch(vodRepositoryProvider)
      .getRecommendations(
        playlistId: ref.watch(activePlaylistIdProvider),
        preferredLanguage: ref.watch(
          settingsProvider.select((s) => s.preferredContentLanguage),
        ),
      );
});

/// "Continuar viendo" — resumable items, most recent first.
final continueWatchingProvider = StreamProvider<List<ProgressEntity>>((ref) {
  return ref.watch(progressRepositoryProvider).watchContinueWatching();
});

/// A single series with its seasons and episodes, for the detail sheet.
final seriesDetailProvider = FutureProvider.family<SeriesEntity?, int>(
  (ref, seriesId) =>
      ref.watch(vodRepositoryProvider).getSeriesWithEpisodes(seriesId),
);

/// Genres present in the library, for the VOD filter chips.
final vodGenresProvider = FutureProvider<List<String>>((ref) {
  return ref
      .watch(vodRepositoryProvider)
      .getGenres(playlistId: ref.watch(activePlaylistIdProvider));
});

/// The hero carousel's source: the newest few titles, with a live channel
/// fallback handled by the widget when the library has no VOD at all.
final heroCandidatesProvider = Provider<AsyncValue<VodRow>>(
  (ref) => ref.watch(recommendationsProvider),
);
