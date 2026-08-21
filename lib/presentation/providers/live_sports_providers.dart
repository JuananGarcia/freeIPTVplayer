import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/category_classifier.dart';
import '../../domain/entities/channel_entity.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/media_language.dart';
import '../../domain/repositories/channel_repository.dart';
import 'playlist_providers.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// A live sports channel promoted to the home dashboard.
class LiveSportsEvent {
  const LiveSportsEvent({
    required this.channel,
    required this.competition,
    required this.score,
  });

  final ChannelEntity channel;

  /// The competition the ranking matched, e.g. "Champions League". Falls back
  /// to the channel's group when nothing specific matched.
  final String competition;

  /// Ranking score; higher means more prominent.
  final int score;
}

/// Ranks the live sports channels worth putting on the dashboard.
///
/// **What this can and cannot know.** An M3U carries no schedule, so the app
/// has no idea which match is on right now — that needs an EPG (the parser
/// already keeps `x-tvg-url` from the playlist header for when we add one).
/// What it can do is rank the sports channels the user is most likely to want:
/// major competitions first, then picture quality, then their preferred
/// language. That is a genuinely useful shortcut, and it is presented as
/// "Deportes en directo" rather than pretending to list fixtures.
final liveSportsProvider = StreamProvider<List<LiveSportsEvent>>((ref) {
  final preferred = ref.watch(
    settingsProvider.select((s) => s.preferredContentLanguage),
  );

  return ref
      .watch(channelRepositoryProvider)
      .watchChannels(
        ChannelQuery(
          playlistId: ref.watch(activePlaylistIdProvider),
          category: MediaCategory.sports,
          preferredLanguage: preferred,
          // Enough to find every competition without reading the thousands
          // of sports channels a big provider list carries.
          limit: _scanLimit,
        ),
      )
      .map((channels) => rankLiveSports(channels, preferred: preferred));
});

/// How many sports channels the ranking looks at. Ordered preferred-language
/// first by SQLite, so the slice is the relevant end of the list.
const int _scanLimit = 400;

/// Competitions worth a dashboard slot, most prominent first.
///
/// Matching is on the normalised channel name and group, so "MOVISTAR LALIGA
/// 4K" and "beIN LaLiga HD" both resolve to LaLiga.
const _competitions = <(String, List<String>)>[
  ('Champions League', ['champions', 'ucl', 'uefa']),
  ('LaLiga', ['laliga', 'la liga']),
  ('Premier League', ['premier league', 'premier']),
  ('NBA', ['nba']),
  ('Fórmula 1', ['formula 1', 'formula1', 'f1']),
  ('MotoGP', ['motogp', 'moto gp']),
  ('NFL', ['nfl']),
  ('Serie A', ['serie a']),
  ('Bundesliga', ['bundesliga']),
  ('Ligue 1', ['ligue 1']),
  ('Copa del Rey', ['copa del rey']),
  ('Europa League', ['europa league']),
  ('Tenis', ['atp', 'wta', 'roland garros', 'wimbledon', 'us open']),
  ('Golf', ['golf', 'pga']),
  ('Ciclismo', ['ciclismo', 'vuelta', 'giro', 'tour de france']),
  ('Fútbol', ['futbol', 'football', 'soccer', 'gol']),
];

/// Pure ranking function, kept out of the provider so it can be unit-tested.
List<LiveSportsEvent> rankLiveSports(
  List<ChannelEntity> channels, {
  MediaLanguage? preferred,
  int limit = 8,
}) {
  final scored = <LiveSportsEvent>[];

  for (final channel in channels) {
    final haystack = CategoryClassifier.normalize(
      '${channel.name} ${channel.rawGroupTitle ?? ''}',
    );

    String? competition;
    var rank = _competitions.length;
    for (var i = 0; i < _competitions.length; i++) {
      final (name, keywords) = _competitions[i];
      if (keywords.any(haystack.contains)) {
        competition = name;
        rank = i;
        break;
      }
    }
    if (competition == null) continue;

    var score = (_competitions.length - rank) * 10;
    score += switch (channel.quality) {
      StreamQuality.uhd => 6,
      StreamQuality.fhd => 4,
      StreamQuality.hd => 2,
      _ => 0,
    };
    if (preferred != null && channel.language == preferred) score += 8;

    scored.add(
      LiveSportsEvent(
        channel: channel,
        competition: competition,
        score: score,
      ),
    );
  }

  // Rank first, then keep one entry per competition, so the winner of each
  // competition is its best channel rather than whichever came first in the
  // playlist. Deduping before sorting would silently prefer list order.
  scored.sort((a, b) => b.score.compareTo(a.score));

  final seenCompetitions = <String>{};
  final events = <LiveSportsEvent>[];
  for (final event in scored) {
    if (!seenCompetitions.add(event.competition)) continue;
    events.add(event);
    if (events.length == limit) break;
  }
  return events;
}
