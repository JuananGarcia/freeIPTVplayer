@Tags(['benchmark'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/data/remote/playlist_source.dart';
import 'package:free_iptv_player/data/repositories/channel_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/playlist_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/vod_repository_impl.dart';
import 'package:free_iptv_player/data/services/m3u_parser_service.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/repositories/channel_repository.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';
import 'package:free_iptv_player/presentation/providers/live_sports_providers.dart';

/// Timings for a provider-sized library.
///
/// Not a pass/fail gate — the assertions are deliberately loose ceilings that
/// only trip on a real regression. The value is the printed numbers, which is
/// how the optimisation work here was checked rather than guessed at.
///
/// Run with: flutter test test/performance_benchmark_test.dart
void main() {
  const channelCount = 12000;
  const movieCount = 9000;
  const episodeCount = 3000;

  late AppDatabase database;
  late PlaylistRepository playlists;
  late ChannelRepositoryImpl channels;
  late VodRepositoryImpl vod;

  String buildPlaylist() {
    final buffer = StringBuffer('#EXTM3U\n');
    const categories = ['DEPORTES', 'NOTICIAS', 'CINE', 'INFANTIL'];
    const languages = ['ES', 'EN', 'FR'];
    const competitions = [
      'LaLiga',
      'Champions League',
      'Premier League',
      'NBA',
      'MotoGP',
    ];

    for (var i = 0; i < channelCount; i++) {
      final category = categories[i % categories.length];
      final language = languages[i % languages.length];
      // Sprinkle real competition names through the sports channels so the
      // ranking has something to find.
      final name = category == 'DEPORTES'
          ? '${competitions[i % competitions.length]} $i FHD'
          : 'Canal $category $i HD';
      buffer
        ..writeln('#EXTINF:-1 group-title="$language | $category",$name')
        ..writeln('http://cdn.example.com/live/$i.m3u8');
    }
    for (var i = 0; i < movieCount; i++) {
      buffer
        ..writeln('#EXTINF:5400 group-title="PELICULAS | GENERO${i % 8}",'
            'Pelicula $i (20${10 + i % 15})')
        ..writeln('http://cdn.example.com/vod/$i.mp4');
    }
    for (var i = 0; i < episodeCount; i++) {
      final series = i ~/ 10;
      buffer
        ..writeln('#EXTINF:2700 group-title="SERIES | DRAMA",'
            'Serie $series S0${1 + i % 3}E${1 + i % 10} - Cap $i')
        ..writeln('http://cdn.example.com/series/$i.mp4');
    }
    return buffer.toString();
  }

  Future<Duration> time(String label, Future<void> Function() body) async {
    final watch = Stopwatch()..start();
    await body();
    watch.stop();
    // ignore: avoid_print
    print('  ${label.padRight(34)} ${watch.elapsedMilliseconds} ms');
    return watch.elapsed;
  }

  setUpAll(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    playlists = PlaylistRepositoryImpl(
      database: database,
      source: PlaylistSource(),
      parser: const M3uParserService(),
    );
    channels = ChannelRepositoryImpl(database);
    vod = VodRepositoryImpl(database);

    // ignore: avoid_print
    print('\n── Free IPTV Player · biblioteca de $channelCount canales, '
        '$movieCount películas, $episodeCount capítulos ──');

    await time('importar la lista completa', () async {
      await playlists.addPlaylist(
        PlaylistDraft.text(name: 'Grande', content: buildPlaylist()),
      );
    });
  });

  tearDownAll(() => database.close());

  test('the dashboard opens without reading the whole library', () async {
    // What the home screen actually asks for: three channels for the hero
    // fallback, the recommendation row, and the ranked sports strip.
    final hero = await time('hero: 3 canales', () async {
      await channels
          .watchChannels(const ChannelQuery(limit: 3))
          .first;
    });

    final recommendations = await time('recomendaciones', () async {
      await vod.getRecommendations();
    });

    final sports = await time('deportes en directo', () async {
      final list = await channels
          .watchChannels(
            const ChannelQuery(category: MediaCategory.sports, limit: 400),
          )
          .first;
      rankLiveSports(list);
    });

    // Ceilings, not targets: a full-table scan here used to cost seconds.
    expect(hero.inMilliseconds, lessThan(400));
    expect(recommendations.inMilliseconds, lessThan(2000));
    expect(sports.inMilliseconds, lessThan(1500));
  });

  test('the VOD screen builds its rows', () async {
    final rows = await time('filas de Cine', () async {
      await vod.watchVodRows().first;
    });
    expect(rows.inMilliseconds, lessThan(6000));
  });

  test('series lists do not materialise their episodes', () async {
    late Duration elapsed;
    elapsed = await time('lista de series (resumen)', () async {
      final list = await vod.watchSeries(limit: 200).first;
      expect(list, isNotEmpty);
      // Season summaries must carry counts without episode objects: this is
      // what keeps a 900-series library cheap to list.
      final season = list.first.seasons.first;
      expect(season.episodeCount, greaterThan(0));
      expect(season.hasEpisodes, isFalse);
    });
    expect(elapsed.inMilliseconds, lessThan(2000));
  });

  test('the channel screen groups the full filtered list', () async {
    final grouped = await time('canales agrupados (todos)', () async {
      final groups = await channels
          .watchGroupedChannels(const ChannelQuery())
          .first;
      expect(groups, isNotEmpty);
    });
    // This one genuinely reads everything — it is the screen's content.
    expect(grouped.inMilliseconds, lessThan(8000));
  });
}
