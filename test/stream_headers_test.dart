import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/data/remote/playlist_source.dart';
import 'package:free_iptv_player/data/repositories/channel_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/playlist_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/vod_repository_impl.dart';
import 'package:free_iptv_player/data/services/m3u_parser_service.dart';
import 'package:free_iptv_player/domain/entities/playable_media.dart';
import 'package:free_iptv_player/domain/repositories/channel_repository.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';

/// A provider list that pins per-stream HTTP headers, which is extremely
/// common: without the exact User-Agent these servers answer 403.
const _playlist = '''
#EXTM3U
#EXTINF:-1 group-title="ES | DEPORTES",Canal Con Cabeceras
#EXTVLCOPT:http-user-agent=AppPlayer/1.0
#EXTVLCOPT:http-referrer=http://portal.example.com/
http://cdn.example.com/live/protegido.m3u8
#EXTINF:-1 group-title="ES | NOTICIAS",Canal Sin Cabeceras
http://cdn.example.com/live/abierto.m3u8
#EXTINF:5400 group-title="PELICULAS | ACCION",Peli Protegida (2024)
#EXTVLCOPT:http-user-agent=AppPlayer/1.0
http://cdn.example.com/vod/peli.mp4
''';

void main() {
  late AppDatabase database;
  late PlaylistRepository playlists;
  late ChannelRepositoryImpl channels;
  late VodRepositoryImpl vod;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    playlists = PlaylistRepositoryImpl(
      database: database,
      source: PlaylistSource(),
      parser: const M3uParserService(),
    );
    channels = ChannelRepositoryImpl(database);
    vod = VodRepositoryImpl(database);

    await playlists.addPlaylist(
      const PlaylistDraft.text(name: 'Con cabeceras', content: _playlist),
    );
  });

  tearDown(() => database.close());

  group('stream headers survive the round trip', () {
    test('a channel carries the headers its playlist declared', () async {
      final all = await channels.watchChannels(const ChannelQuery()).first;
      final protected = all.firstWhere(
        (c) => c.name == 'Canal Con Cabeceras',
      );

      expect(protected.headers, {
        'User-Agent': 'AppPlayer/1.0',
        'Referer': 'http://portal.example.com/',
      });
    });

    test('a channel without headers reports an empty map, not null', () async {
      final all = await channels.watchChannels(const ChannelQuery()).first;
      final open = all.firstWhere((c) => c.name == 'Canal Sin Cabeceras');

      expect(open.headers, isEmpty);
    });

    test('a movie carries its headers', () async {
      final movies = await vod.watchMovies().first;
      expect(movies, isNotEmpty);
      expect(movies.first.headers, containsPair('User-Agent', 'AppPlayer/1.0'));
    });

    test('PlayableMedia forwards a channel\'s headers to the player', () async {
      final all = await channels.watchChannels(const ChannelQuery()).first;
      final protected = all.firstWhere(
        (c) => c.name == 'Canal Con Cabeceras',
      );

      final media = PlayableMedia.fromChannel(protected);

      // This is the value that must reach media_kit's `Media(httpHeaders:)`.
      // Dropping it here is what makes protected streams fail with 403 while
      // open ones play fine.
      expect(media.headers, containsPair('User-Agent', 'AppPlayer/1.0'));
      expect(media.headers, containsPair('Referer', 'http://portal.example.com/'));
    });

    test('PlayableMedia forwards a movie\'s headers', () async {
      final movies = await vod.watchMovies().first;
      final media = PlayableMedia.fromMovie(movies.first);

      expect(media.headers, containsPair('User-Agent', 'AppPlayer/1.0'));
    });
  });
}
