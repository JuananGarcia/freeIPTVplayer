import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/channel_entity.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';
import '../../domain/repositories/channel_repository.dart';
import 'playlist_providers.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// The channels screen's filter state: category chip, language chip, search.
class ChannelFilter {
  const ChannelFilter({
    this.category,
    this.language,
    this.search = '',
    this.favoritesOnly = false,
  });

  /// null renders as the "Todos" chip.
  final MediaCategory? category;

  /// null renders as "Todos los idiomas".
  final MediaLanguage? language;

  final String search;
  final bool favoritesOnly;

  ChannelFilter copyWith({
    MediaCategory? category,
    MediaLanguage? language,
    String? search,
    bool? favoritesOnly,
    bool clearCategory = false,
    bool clearLanguage = false,
  }) => ChannelFilter(
    category: clearCategory ? null : (category ?? this.category),
    language: clearLanguage ? null : (language ?? this.language),
    search: search ?? this.search,
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
  );
}

class ChannelFilterNotifier extends Notifier<ChannelFilter> {
  @override
  ChannelFilter build() => const ChannelFilter();

  /// Tapping the active chip clears it, which is how the design's pill
  /// toggles behave.
  void toggleCategory(MediaCategory? category) {
    if (category == null || state.category == category) {
      state = state.copyWith(clearCategory: true);
      return;
    }
    state = state.copyWith(category: category);
  }

  void toggleLanguage(MediaLanguage? language) {
    if (language == null || state.language == language) {
      state = state.copyWith(clearLanguage: true);
      return;
    }
    state = state.copyWith(language: language);
  }

  void setSearch(String value) => state = state.copyWith(search: value);

  void toggleFavorites() =>
      state = state.copyWith(favoritesOnly: !state.favoritesOnly);

  void clear() => state = const ChannelFilter();
}

final channelFilterProvider =
    NotifierProvider<ChannelFilterNotifier, ChannelFilter>(
      ChannelFilterNotifier.new,
    );

/// Builds the repository query from filter + active playlist.
final _channelQueryProvider = Provider<ChannelQuery>((ref) {
  final filter = ref.watch(channelFilterProvider);
  return ChannelQuery(
    playlistId: ref.watch(activePlaylistIdProvider),
    category: filter.category,
    language: filter.language,
    search: filter.search.isEmpty ? null : filter.search,
    favoritesOnly: filter.favoritesOnly,
    preferredLanguage: ref.watch(
      settingsProvider.select((s) => s.preferredContentLanguage),
    ),
  );
});

/// Flat filtered list — used by search results and the mobile list.
final filteredChannelsProvider = StreamProvider<List<ChannelEntity>>((ref) {
  final query = ref.watch(_channelQueryProvider);
  return ref.watch(channelRepositoryProvider).watchChannels(query);
});

/// Category → language → channels, the shape the desktop screen renders.
final groupedChannelsProvider = StreamProvider<List<CategoryGroup>>((ref) {
  final query = ref.watch(_channelQueryProvider);
  return ref.watch(channelRepositoryProvider).watchGroupedChannels(query);
});

/// Counts for the category chips.
final categoryCountsProvider = StreamProvider<Map<MediaCategory, int>>((ref) {
  return ref
      .watch(channelRepositoryProvider)
      .watchCategoryCounts(playlistId: ref.watch(activePlaylistIdProvider));
});

/// Counts for the language chips, narrowed by the selected category.
final languageCountsProvider = StreamProvider<Map<MediaLanguage, int>>((ref) {
  final filter = ref.watch(channelFilterProvider);
  return ref
      .watch(channelRepositoryProvider)
      .watchLanguageCounts(
        playlistId: ref.watch(activePlaylistIdProvider),
        category: filter.category,
      );
});

/// A short, cheap slice of the channel list.
///
/// The dashboard only ever shows a few live channels as a hero fallback.
/// Watching [filteredChannelsProvider] for that pulls every row of a
/// 15 000-channel playlist into memory on each change; this asks SQLite for
/// exactly what the screen renders.
final topChannelsProvider = StreamProvider.family<List<ChannelEntity>, int>((
  ref,
  limit,
) {
  return ref.watch(channelRepositoryProvider).watchChannels(
    ChannelQuery(
      playlistId: ref.watch(activePlaylistIdProvider),
      preferredLanguage: ref.watch(
        settingsProvider.select((s) => s.preferredContentLanguage),
      ),
      limit: limit,
    ),
  );
});

/// Total shown in the "N resultados" label.
///
/// Derived from [groupedChannelsProvider], which the screen already watches.
/// Reading [filteredChannelsProvider] here instead would open a second stream
/// over the same tens of thousands of rows purely to call `.length`.
final channelResultCountProvider = Provider<int>((ref) {
  return ref.watch(groupedChannelsProvider).maybeWhen(
    data: (groups) =>
        groups.fold<int>(0, (sum, group) => sum + group.channelCount),
    orElse: () => 0,
  );
});
