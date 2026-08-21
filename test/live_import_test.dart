// The prints here are the point: this test is a diagnostic run against a
// real provider list, and its output is what you read to spot
// misclassification.
// ignore_for_file: avoid_print

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/data/remote/playlist_source.dart';
import 'package:free_iptv_player/data/repositories/channel_repository_impl.dart';
import 'package:free_iptv_player/data/repositories/playlist_repository_impl.dart';
import 'package:free_iptv_player/data/services/m3u_parser_service.dart';
import 'package:free_iptv_player/domain/repositories/channel_repository.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';

/// Opt-in: this test hits the public internet, so it is skipped unless
/// explicitly requested. Run it with:
///
///     flutter test --dart-define=LIVE_TESTS=true
///
/// Keeping it out of the default run means an offline machine or a sandboxed
/// CI job still gets a green suite, while the real-world import path stays
/// exercisable on demand — it is what surfaced the tvg-id feed-qualifier and
/// phantom-series bugs.
const _liveTestsEnabled = bool.fromEnvironment('LIVE_TESTS');

/// Live network test against a real public IPTV playlist (iptv-org).
void main() {
  test('imports a real-world public playlist end to end', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final repo = PlaylistRepositoryImpl(
      database: db,
      source: PlaylistSource(),
      parser: const M3uParserService(),
    );

    final playlist = await repo.addPlaylist(
      const PlaylistDraft.url(
        name: 'iptv-org España',
        url: 'https://iptv-org.github.io/iptv/countries/es.m3u',
      ),
    );

    print('--- imported: ${playlist.name}');
    print('    channels=${playlist.channelCount} movies=${playlist.movieCount} series=${playlist.seriesCount}');

    expect(playlist.channelCount, greaterThan(20));

    final channels = ChannelRepositoryImpl(db);
    final cats = await channels.watchCategoryCounts().first;
    print('--- categories: $cats');
    final langs = await channels.watchLanguageCounts().first;
    print('--- languages: ${langs.map((k, v) => MapEntry(k.code, v))}');

    final groups = await channels.watchGroupedChannels(const ChannelQuery()).first;
    for (final g in groups.take(3)) {
      print('    ${g.category.label} (${g.channelCount}) -> '
          '${g.languageGroups.map((l) => "${l.language.code}:${l.channels.length}").join(", ")}');
    }
    final sample = (await channels.watchChannels(const ChannelQuery()).first).take(5);
    for (final c in sample) {
      print('    · ${c.name} | ${c.category.label} | ${c.language.code} | ${c.quality.label} | logo=${c.logoUrl != null}');
    }
    expect(cats, isNotEmpty);
    expect(groups, isNotEmpty);
  },
      timeout: const Timeout(Duration(minutes: 3)),
      skip: _liveTestsEnabled
          ? null
          : 'live network test — run with --dart-define=LIVE_TESTS=true');
}
