import '../entities/playlist_entity.dart';

/// A playlist the user is about to add, before it has an id.
class PlaylistDraft {
  const PlaylistDraft({
    required this.name,
    required this.sourceType,
    required this.source,
    this.rawContent,
  });

  /// Remote list.
  const PlaylistDraft.url({required String name, required String url})
    : this(name: name, sourceType: PlaylistSourceType.url, source: url);

  /// Local file on disk.
  const PlaylistDraft.file({required String name, required String path})
    : this(name: name, sourceType: PlaylistSourceType.file, source: path);

  /// Text the user pasted into the app.
  const PlaylistDraft.text({required String name, required String content})
    : this(
        name: name,
        sourceType: PlaylistSourceType.text,
        source: '',
        rawContent: content,
      );

  final String name;
  final PlaylistSourceType sourceType;
  final String source;

  /// Only set for [PlaylistSourceType.text].
  final String? rawContent;
}

/// Manages the set of M3U lists and their (re)ingestion.
///
/// Every method throws a [Failure] subclass on error; nothing here returns
/// null to signal failure.
abstract interface class PlaylistRepository {
  /// Reactive list of every saved playlist, newest activity first.
  Stream<List<PlaylistEntity>> watchPlaylists();

  Future<List<PlaylistEntity>> getPlaylists();

  Future<PlaylistEntity?> getPlaylist(int id);

  /// Fetches/reads [draft], parses it and stores its contents.
  ///
  /// Throws [NetworkFailure], [StorageFailure] or [ParseFailure].
  Future<PlaylistEntity> addPlaylist(PlaylistDraft draft);

  /// Re-reads a URL or file playlist and replaces its contents in place.
  ///
  /// Throws [ValidationFailure] if the playlist is not refreshable.
  Future<PlaylistEntity> refreshPlaylist(int id);

  Future<void> renamePlaylist(int id, String name);

  /// Removes the playlist and every channel / movie / series that came with
  /// it. Progress rows for those items are removed too.
  Future<void> deletePlaylist(int id);
}
