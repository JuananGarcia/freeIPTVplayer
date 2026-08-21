import 'package:drift/drift.dart';

/// User-added M3U lists.
@DataClassName('PlaylistRow')
class Playlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();

  /// `PlaylistSourceType.name`.
  TextColumn get sourceType => text().withLength(max: 16)();

  /// URL or absolute file path; empty for pasted text.
  TextColumn get source => text().withDefault(const Constant(''))();

  /// Raw M3U kept only for pasted lists, so they survive an app reinstall
  /// restore and can be re-parsed after a parser upgrade.
  TextColumn get rawContent => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Message from the last failed refresh; null when the last run was fine.
  TextColumn get lastError => text().nullable()();

  /// Entries the parser had to skip on the last import.
  IntColumn get malformedCount => integer().withDefault(const Constant(0))();
}

/// Live channels.
@DataClassName('ChannelRow')
class Channels extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId =>
      integer().references(Playlists, #id, onDelete: KeyAction.cascade)();

  TextColumn get name => text()();
  TextColumn get url => text()();

  /// `MediaCategory.name`.
  TextColumn get category => text().withLength(max: 24)();

  /// `MediaLanguage.name`.
  TextColumn get language => text().withLength(max: 16)();

  /// `StreamQuality.name`.
  TextColumn get quality => text().withLength(max: 12)();

  TextColumn get tvgId => text().nullable()();
  TextColumn get tvgName => text().nullable()();
  TextColumn get logoUrl => text().nullable()();
  TextColumn get groupTitle => text().nullable()();

  /// JSON map of HTTP headers required by the stream, if any.
  TextColumn get headersJson => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get sortIndex => integer().withDefault(const Constant(0))();

  /// Lowercased `name + groupTitle`, maintained on insert so filtering does
  /// not need `LOWER()` on every row of a 100k-entry list.
  TextColumn get searchIndex => text().withDefault(const Constant(''))();
}

/// VOD films.
@DataClassName('MovieRow')
class Movies extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId =>
      integer().references(Playlists, #id, onDelete: KeyAction.cascade)();

  TextColumn get title => text()();
  TextColumn get url => text()();
  TextColumn get language => text().withLength(max: 16)();

  TextColumn get posterUrl => text().nullable()();
  TextColumn get genre => text().nullable()();
  IntColumn get year => integer().nullable()();

  /// Runtime in seconds; null when the playlist did not state one.
  IntColumn get durationSeconds => integer().nullable()();

  TextColumn get plot => text().nullable()();
  RealColumn get rating => real().nullable()();
  TextColumn get groupTitle => text().nullable()();
  TextColumn get headersJson => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get addedAt => dateTime()();
  TextColumn get searchIndex => text().withDefault(const Constant(''))();
}

/// VOD series headers. Episodes hang off this via [Episodes].
@DataClassName('SeriesRow')
class SeriesTable extends Table {
  @override
  String get tableName => 'series';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId =>
      integer().references(Playlists, #id, onDelete: KeyAction.cascade)();

  TextColumn get title => text()();
  TextColumn get language => text().withLength(max: 16)();

  TextColumn get posterUrl => text().nullable()();
  TextColumn get genre => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get plot => text().nullable()();
  RealColumn get rating => real().nullable()();
  TextColumn get groupTitle => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get addedAt => dateTime()();
  TextColumn get searchIndex => text().withDefault(const Constant(''))();

  /// One series per (playlist, title) — the parser folds every matching
  /// episode into the same row.
  @override
  List<Set<Column>> get uniqueKeys => [
    {playlistId, title},
  ];
}

@DataClassName('EpisodeRow')
class Episodes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get seriesId =>
      integer().references(SeriesTable, #id, onDelete: KeyAction.cascade)();

  IntColumn get seasonNumber => integer()();
  IntColumn get episodeNumber => integer()();

  TextColumn get title => text()();
  TextColumn get url => text()();
  TextColumn get stillUrl => text().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  TextColumn get plot => text().nullable()();
  TextColumn get headersJson => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {seriesId, seasonNumber, episodeNumber},
  ];
}

/// Playback positions backing "Continuar viendo".
@DataClassName('ProgressRow')
class ProgressEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `PlayableKind.name`.
  TextColumn get kind => text().withLength(max: 16)();

  /// Id of the channel / movie / episode.
  IntColumn get itemId => integer()();

  TextColumn get title => text()();
  TextColumn get subtitle => text().nullable()();

  IntColumn get positionSeconds => integer()();
  IntColumn get durationSeconds => integer()();

  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get streamUrl => text().nullable()();
  IntColumn get seriesId => integer().nullable()();

  /// Genre of the watched item, so recommendations can be computed without
  /// joining back to the VOD tables.
  TextColumn get genre => text().nullable()();

  /// One row per item; saving again updates it in place.
  @override
  List<Set<Column>> get uniqueKeys => [
    {kind, itemId},
  ];
}

/// Key/value app settings (active playlist, autoplay, buffer size…).
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
