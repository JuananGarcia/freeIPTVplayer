import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/error/failures.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/data/remote/playlist_source.dart';
import 'package:free_iptv_player/data/repositories/channel_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/playlist_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/progress_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/vod_repository_impl.dart';
import 'package:free_iptv_player/data/services/m3u_parser_service.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';
import 'package:free_iptv_player/domain/entities/playable_media.dart';
import 'package:free_iptv_player/domain/entities/progress_entity.dart';
import 'package:free_iptv_player/domain/repositories/channel_repository.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';

/// A playlist exercising every branch: live channels in three categories and
/// two languages, one film, and a two-season series.
const _playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="laliga.es" tvg-logo="http://cdn/ll.png" group-title="Deportes · Fútbol",Movistar LaLiga 4K
http://stream.example.com/laliga.m3u8
#EXTINF:-1 tvg-id="dazn.es" group-title="Deportes · Motor",DAZN 1 FHD
http://stream.example.com/dazn.m3u8
#EXTINF:-1 tvg-id="skysports.uk" group-title="Deportes · Multi",Sky Sport Arena
http://stream.example.com/sky.m3u8
#EXTINF:-1 tvg-id="24h.es" group-title="Noticias · Nacional",RTVE 24H
http://stream.example.com/24h.m3u8
#EXTINF:-1 tvg-id="france24.fr" group-title="Noticias · Internacional",France 24
http://stream.example.com/f24.m3u8
#EXTINF:7680 tvg-logo="http://cdn/fs.jpg" group-title="Cine · Ciencia Ficción",Fractura Solar (2025)
http://vod.example.com/movies/fractura.mkv
#EXTINF:-1 group-title="Series · Drama",Puerto Ambar S01E01 Llegada
http://vod.example.com/pa-s01e01.mp4
#EXTINF:-1 group-title="Series · Drama",Puerto Ambar S01E02 El muelle
http://vod.example.com/pa-s01e02.mp4
#EXTINF:-1 group-title="Series · Drama",Puerto Ambar S02E01 Marea baja
http://vod.example.com/pa-s02e01.mp4
''';

void main() {
  late AppDatabase db;
  late PlaylistRepositoryImpl playlists;
  late ChannelRepositoryImpl channels;
  late VodRepositoryImpl vod;
  late ProgressRepositoryImpl progress;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    playlists = PlaylistRepositoryImpl(
      database: db,
      source: PlaylistSource(),
      parser: const M3uParserService(),
    );
    channels = ChannelRepositoryImpl(db);
    vod = VodRepositoryImpl(db);
    progress = ProgressRepositoryImpl(db);
  });

  tearDown(() => db.close());

  Future<int> addFixture() async {
    final playlist = await playlists.addPlaylist(
      const PlaylistDraft.text(name: 'Prueba', content: _playlist),
    );
    return playlist.id;
  }

  group('PlaylistRepository', () {
    test('imports a pasted playlist and reports its counts', () async {
      final playlist = await playlists.addPlaylist(
        const PlaylistDraft.text(name: 'Prueba', content: _playlist),
      );

      expect(playlist.name, 'Prueba');
      expect(playlist.channelCount, 5);
      expect(playlist.movieCount, 1);
      expect(playlist.seriesCount, 1);
      expect(playlist.totalItems, 7);
    });

    test('rejects an empty name', () async {
      expect(
        () => playlists.addPlaylist(
          const PlaylistDraft.text(name: '   ', content: _playlist),
        ),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('leaves no playlist row behind when parsing fails', () async {
      await expectLater(
        playlists.addPlaylist(
          const PlaylistDraft.text(name: 'Rota', content: '# nothing here'),
        ),
        throwsA(isA<ParseFailure>()),
      );
      expect(await playlists.getPlaylists(), isEmpty);
    });

    test('refuses to refresh a pasted playlist', () async {
      final id = await addFixture();
      expect(
        () => playlists.refreshPlaylist(id),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('renames a playlist', () async {
      final id = await addFixture();
      await playlists.renamePlaylist(id, 'Nuevo nombre');
      expect((await playlists.getPlaylist(id))!.name, 'Nuevo nombre');
    });

    test('rejects an empty rename', () async {
      final id = await addFixture();
      expect(
        () => playlists.renamePlaylist(id, '  '),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('deleting a playlist cascades to all of its content', () async {
      final id = await addFixture();
      await playlists.deletePlaylist(id);

      expect(await playlists.getPlaylists(), isEmpty);
      expect(await db.select(db.channels).get(), isEmpty);
      expect(await db.select(db.movies).get(), isEmpty);
      expect(await db.select(db.seriesTable).get(), isEmpty);
      expect(await db.select(db.episodes).get(), isEmpty);
    });

    test('deleting a playlist also clears its progress rows', () async {
      final id = await addFixture();
      final movie = (await vod.watchMovies().first).single;

      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(minutes: 30),
        duration: const Duration(minutes: 120),
      );
      expect(await db.select(db.progressEntries).get(), hasLength(1));

      await playlists.deletePlaylist(id);
      expect(await db.select(db.progressEntries).get(), isEmpty);
    });
  });

  group('ChannelRepository', () {
    test('filters by category', () async {
      await addFixture();
      final sports = await channels
          .watchChannels(const ChannelQuery(category: MediaCategory.sports))
          .first;
      expect(sports, hasLength(3));
    });

    test('filters by language', () async {
      await addFixture();
      final english = await channels
          .watchChannels(const ChannelQuery(language: MediaLanguage.english))
          .first;
      expect(english.map((c) => c.name), contains('Sky Sport Arena'));
    });

    test('filters by search across name and group', () async {
      await addFixture();
      final found = await channels
          .watchChannels(const ChannelQuery(search: 'motor'))
          .first;
      expect(found.single.name, 'DAZN 1');
    });

    test('search ignores accents and case', () async {
      await addFixture();
      final found = await channels
          .watchChannels(const ChannelQuery(search: 'FUTBOL'))
          .first;
      expect(found.single.name, 'Movistar LaLiga');
    });

    test('reports category counts in enum order', () async {
      await addFixture();
      final counts = await channels.watchCategoryCounts().first;
      expect(counts[MediaCategory.sports], 3);
      expect(counts[MediaCategory.news], 2);
      // Only categories with channels appear.
      expect(counts.containsKey(MediaCategory.kids), isFalse);
      expect(counts.keys.first, MediaCategory.sports);
    });

    test('language counts narrow to the selected category', () async {
      await addFixture();
      final all = await channels.watchLanguageCounts().first;
      expect(all[MediaLanguage.spanish], 3);

      final news = await channels
          .watchLanguageCounts(category: MediaCategory.news)
          .first;
      expect(news[MediaLanguage.spanish], 1);
      expect(news[MediaLanguage.french], 1);
    });

    test('groups by category then language', () async {
      await addFixture();
      final groups = await channels
          .watchGroupedChannels(const ChannelQuery())
          .first;

      final sports = groups.firstWhere(
        (g) => g.category == MediaCategory.sports,
      );
      expect(sports.channelCount, 3);
      // Spanish (2 channels) sorts ahead of English (1).
      expect(sports.languageGroups.first.language, MediaLanguage.spanish);
      expect(sports.languageGroups.first.channels, hasLength(2));
      expect(sports.languageGroups.last.language, MediaLanguage.english);
    });

    test('toggles a favourite', () async {
      await addFixture();
      final channel = (await channels.watchChannels(const ChannelQuery()).first)
          .first;

      await channels.setFavorite(channel.id, isFavorite: true);
      final favorites = await channels
          .watchChannels(const ChannelQuery(favoritesOnly: true))
          .first;
      expect(favorites.single.id, channel.id);
    });
  });

  group('VodRepository', () {
    test('stores the film with its parsed metadata', () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;

      expect(movie.title, 'Fractura Solar (2025)');
      expect(movie.year, 2025);
      expect(movie.duration, const Duration(seconds: 7680));
      expect(movie.genre, 'Ciencia Ficción');
      expect(movie.posterUrl, 'http://cdn/fs.jpg');
    });

    test('folds episodes into one series with two seasons', () async {
      await addFixture();
      final list = await vod.watchSeries().first;
      expect(list, hasLength(1));
      expect(list.single.title, 'Puerto Ambar');
      expect(list.single.seasonCount, 2);
      expect(list.single.episodeCount, 3);
    });

    test('loads a series with its ordered seasons and episodes', () async {
      await addFixture();
      final id = (await vod.watchSeries().first).single.id;
      final series = await vod.getSeriesWithEpisodes(id);

      expect(series!.seasons.map((s) => s.seasonNumber), [1, 2]);
      expect(series.seasons.first.episodes, hasLength(2));
      expect(series.seasons.first.episodes.first.title, 'Llegada');
      expect(series.firstEpisode!.episodeNumber, 1);
    });

    test('episodeAfter walks across the season boundary', () async {
      await addFixture();
      final id = (await vod.watchSeries().first).single.id;
      final series = (await vod.getSeriesWithEpisodes(id))!;

      final lastOfSeasonOne = series.seasons.first.episodes.last;
      final next = series.episodeAfter(lastOfSeasonOne);
      expect(next!.seasonNumber, 2);
      expect(next.episodeNumber, 1);
    });

    test('lists genres by popularity', () async {
      await addFixture();
      final genres = await vod.getGenres();
      expect(genres, containsAll(['Ciencia Ficción', 'Drama']));
    });

    test('recommends recent additions when there is no history', () async {
      await addFixture();
      final row = await vod.getRecommendations();
      expect(row.title, 'Recién añadido');
      expect(row.isEmpty, isFalse);
    });

    test('recommends by genre once something has been watched', () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;

      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(minutes: 20),
        duration: const Duration(minutes: 128),
      );

      final row = await vod.getRecommendations();
      expect(row.title, 'Porque viste Ciencia Ficción');
      expect(row.movies.map((m) => m.title), contains(movie.title));
    });
  });

  group('ProgressRepository', () {
    test('saves and reads back a position', () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;

      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(minutes: 30),
        duration: const Duration(minutes: 120),
      );

      final stored = await progress.getProgress(PlayableKind.movie, movie.id);
      expect(stored!.positionSeconds, 1800);
      expect(stored.fraction, closeTo(0.25, 0.001));
      expect(stored.isResumable, isTrue);
      expect(stored.remainingLabel, '1 H 30');
      // The genre is denormalised so recommendations stay a single query.
      expect(stored.streamUrl, movie.url);
    });

    test('upserts rather than duplicating', () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;
      final media = PlayableMedia.fromMovie(movie);

      await progress.saveProgress(
        media: media,
        position: const Duration(minutes: 10),
        duration: const Duration(minutes: 120),
      );
      await progress.saveProgress(
        media: media,
        position: const Duration(minutes: 40),
        duration: const Duration(minutes: 120),
      );

      expect(await db.select(db.progressEntries).get(), hasLength(1));
      final stored = await progress.getProgress(PlayableKind.movie, movie.id);
      expect(stored!.position, const Duration(minutes: 40));
    });

    test('ignores live channels', () async {
      await addFixture();
      final channel = (await channels.watchChannels(const ChannelQuery()).first)
          .first;

      await progress.saveProgress(
        media: PlayableMedia.fromChannel(channel),
        position: const Duration(minutes: 5),
        duration: const Duration(minutes: 60),
      );

      expect(await db.select(db.progressEntries).get(), isEmpty);
    });

    test('continue watching excludes barely-started and finished items',
        () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;
      final series = (await vod.getSeriesWithEpisodes(
        (await vod.watchSeries().first).single.id,
      ))!;

      // 1 % in — below the resumable floor.
      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(seconds: 72),
        duration: const Duration(minutes: 120),
      );
      // 50 % in — squarely resumable.
      await progress.saveProgress(
        media: PlayableMedia.fromEpisode(
          series.seasons.first.episodes.first,
          series: series,
        ),
        position: const Duration(minutes: 25),
        duration: const Duration(minutes: 50),
      );
      // 99 % in — effectively finished.
      await progress.saveProgress(
        media: PlayableMedia.fromEpisode(
          series.seasons.first.episodes.last,
          series: series,
        ),
        position: const Duration(minutes: 49, seconds: 30),
        duration: const Duration(minutes: 50),
      );

      final resumable = await progress.watchContinueWatching().first;
      expect(resumable, hasLength(1));
      expect(resumable.single.subtitle, contains('T1 · E1'));
    });

    test('clears one row and then all rows', () async {
      await addFixture();
      final movie = (await vod.watchMovies().first).single;

      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(minutes: 30),
        duration: const Duration(minutes: 120),
      );
      await progress.clearProgress(PlayableKind.movie, movie.id);
      expect(await progress.getProgress(PlayableKind.movie, movie.id), isNull);

      await progress.saveProgress(
        media: PlayableMedia.fromMovie(movie),
        position: const Duration(minutes: 30),
        duration: const Duration(minutes: 120),
      );
      await progress.clearAll();
      expect(await db.select(db.progressEntries).get(), isEmpty);
    });
  });
}
