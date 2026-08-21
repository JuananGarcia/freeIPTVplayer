import '../entities/channel_entity.dart';
import '../entities/media_category.dart';
import '../entities/media_language.dart';

/// Filters applied to the channel list. All fields are optional; a null field
/// means "do not narrow on this axis".
class ChannelQuery {
  const ChannelQuery({
    this.playlistId,
    this.category,
    this.language,
    this.search,
    this.favoritesOnly = false,
    this.preferredLanguage,
    this.limit,
  });

  final int? playlistId;
  final MediaCategory? category;
  final MediaLanguage? language;

  /// Case-insensitive substring match against name and group title.
  final String? search;

  final bool favoritesOnly;

  /// Reorders rather than filters: channels in this language come first.
  final MediaLanguage? preferredLanguage;

  /// Caps the rows SQLite returns. A provider list holds tens of thousands of
  /// channels; a caller that needs three must not pull all of them.
  final int? limit;

  ChannelQuery copyWith({
    int? playlistId,
    MediaCategory? category,
    MediaLanguage? language,
    String? search,
    bool? favoritesOnly,
    MediaLanguage? preferredLanguage,
    int? limit,
    bool clearPlaylist = false,
    bool clearCategory = false,
    bool clearLanguage = false,
    bool clearSearch = false,
  }) => ChannelQuery(
    playlistId: clearPlaylist ? null : (playlistId ?? this.playlistId),
    category: clearCategory ? null : (category ?? this.category),
    language: clearLanguage ? null : (language ?? this.language),
    search: clearSearch ? null : (search ?? this.search),
    favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    limit: limit ?? this.limit,
  );
}

abstract interface class ChannelRepository {
  /// Flat, filtered channel list in playlist order.
  Stream<List<ChannelEntity>> watchChannels(ChannelQuery query);

  /// The same data grouped for the channels screen: by category, and within
  /// each category by language.
  Stream<List<CategoryGroup>> watchGroupedChannels(ChannelQuery query);

  /// Categories that actually have channels, with their counts — used to
  /// build the filter chips without loading every channel.
  Stream<Map<MediaCategory, int>> watchCategoryCounts({int? playlistId});

  /// Languages present, with counts.
  Stream<Map<MediaLanguage, int>> watchLanguageCounts({
    int? playlistId,
    MediaCategory? category,
  });

  Future<ChannelEntity?> getChannel(int id);

  Future<void> setFavorite(int channelId, {required bool isFavorite});
}
