import 'package:drift/drift.dart';

import '../../domain/entities/channel_entity.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';
import '../../domain/repositories/channel_repository.dart';
import '../local/database.dart';
import '../mappers/entity_mappers.dart';
import '../services/category_classifier.dart';

class ChannelRepositoryImpl implements ChannelRepository {
  ChannelRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Stream<List<ChannelEntity>> watchChannels(ChannelQuery query) =>
      _buildQuery(query).watch().map(
        (rows) => [for (final row in rows) row.toEntity()],
      );

  @override
  Stream<List<CategoryGroup>> watchGroupedChannels(ChannelQuery query) =>
      watchChannels(query).map(
        (channels) => groupByCategoryAndLanguage(
          channels,
          preferred: query.preferredLanguage,
        ),
      );

  @override
  Stream<Map<MediaCategory, int>> watchCategoryCounts({int? playlistId}) {
    final channels = _db.channels;
    final countExp = channels.id.count();
    final statement = _db.selectOnly(channels)
      ..addColumns([channels.category, countExp])
      ..groupBy([channels.category]);
    if (playlistId != null) {
      statement.where(channels.playlistId.equals(playlistId));
    }

    return statement.watch().map((rows) {
      final counts = <MediaCategory, int>{};
      for (final row in rows) {
        final category = MediaCategory.fromName(row.read(channels.category));
        counts[category] = (counts[category] ?? 0) + (row.read(countExp) ?? 0);
      }
      return _sortedByCategoryOrder(counts);
    });
  }

  @override
  Stream<Map<MediaLanguage, int>> watchLanguageCounts({
    int? playlistId,
    MediaCategory? category,
  }) {
    final channels = _db.channels;
    final countExp = channels.id.count();
    final statement = _db.selectOnly(channels)
      ..addColumns([channels.language, countExp])
      ..groupBy([channels.language]);

    Expression<bool>? predicate;
    if (playlistId != null) {
      predicate = channels.playlistId.equals(playlistId);
    }
    if (category != null) {
      final categoryPredicate = channels.category.equals(category.name);
      predicate = predicate == null
          ? categoryPredicate
          : predicate & categoryPredicate;
    }
    if (predicate != null) statement.where(predicate);

    return statement.watch().map((rows) {
      final counts = <MediaLanguage, int>{};
      for (final row in rows) {
        final language = _languageFromName(row.read(channels.language));
        counts[language] = (counts[language] ?? 0) + (row.read(countExp) ?? 0);
      }
      // Most populated language first — the UI preselects the head.
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return {for (final entry in sorted) entry.key: entry.value};
    });
  }

  @override
  Future<ChannelEntity?> getChannel(int id) async {
    final row = await (_db.select(
      _db.channels,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<void> setFavorite(int channelId, {required bool isFavorite}) async {
    await (_db.update(_db.channels)..where((c) => c.id.equals(channelId)))
        .write(ChannelsCompanion(isFavorite: Value(isFavorite)));
  }

  // --- Internals ----------------------------------------------------------

  SimpleSelectStatement<$ChannelsTable, ChannelRow> _buildQuery(
    ChannelQuery query,
  ) {
    final preferred = query.preferredLanguage;
    final statement = _db.select(_db.channels)
      ..orderBy([
        // Preferred language first, then the playlist's own order. SQLite
        // sorts false before true, so this needs to be descending.
        if (preferred != null)
          (c) => OrderingTerm.desc(c.language.equals(preferred.name)),
        (c) => OrderingTerm.asc(c.sortIndex),
        (c) => OrderingTerm.asc(c.name),
      ]);

    if (query.playlistId != null) {
      statement.where((c) => c.playlistId.equals(query.playlistId!));
    }
    if (query.category != null) {
      statement.where((c) => c.category.equals(query.category!.name));
    }
    if (query.language != null) {
      statement.where((c) => c.language.equals(query.language!.name));
    }
    if (query.favoritesOnly) {
      statement.where((c) => c.isFavorite.equals(true));
    }

    if (query.limit != null) statement.limit(query.limit!);

    final search = query.search?.trim();
    if (search != null && search.isNotEmpty) {
      // searchIndex is stored pre-normalised, so the needle is normalised too
      // and the comparison stays a plain indexed LIKE.
      final needle = CategoryClassifier.normalize(search);
      if (needle.isNotEmpty) {
        statement.where((c) => c.searchIndex.contains(needle));
      }
    }

    return statement;
  }

  static MediaLanguage _languageFromName(String? name) =>
      MediaLanguage.values.firstWhere(
        (l) => l.name == name,
        orElse: () => MediaLanguage.unknown,
      );

  static Map<MediaCategory, int> _sortedByCategoryOrder(
    Map<MediaCategory, int> counts,
  ) {
    // Declaration order in the enum is the designed display order.
    final ordered = <MediaCategory, int>{};
    for (final category in MediaCategory.values) {
      final count = counts[category];
      if (count != null && count > 0) ordered[category] = count;
    }
    return ordered;
  }
}

/// Builds the `Categoría > Idioma > canales` hierarchy the channels screen
/// renders. Exposed at library level so it can be unit-tested without a
/// database.
List<CategoryGroup> groupByCategoryAndLanguage(
  List<ChannelEntity> channels, {
  MediaLanguage? preferred,
}) {
  final byCategory = <MediaCategory, Map<MediaLanguage, List<ChannelEntity>>>{};

  for (final channel in channels) {
    byCategory
        .putIfAbsent(channel.category, () => {})
        .putIfAbsent(channel.language, () => [])
        .add(channel);
  }

  final groups = <CategoryGroup>[];
  // Iterate the enum, not the map, so the order is the designed one.
  for (final category in MediaCategory.values) {
    final languages = byCategory[category];
    if (languages == null || languages.isEmpty) continue;

    // Preferred language first, then largest band, unknown always last.
    final entries = languages.entries.toList()
      ..sort((a, b) {
        if (preferred != null) {
          if (a.key == preferred) return -1;
          if (b.key == preferred) return 1;
        }
        if (a.key == MediaLanguage.unknown) return 1;
        if (b.key == MediaLanguage.unknown) return -1;
        final byCount = b.value.length.compareTo(a.value.length);
        return byCount != 0 ? byCount : a.key.code.compareTo(b.key.code);
      });

    groups.add(
      CategoryGroup(
        category: category,
        languageGroups: [
          for (final entry in entries)
            LanguageGroup(language: entry.key, channels: entry.value),
        ],
      ),
    );
  }

  return groups;
}
