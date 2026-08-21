import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/domain/entities/channel_entity.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';
import 'package:free_iptv_player/presentation/providers/live_sports_providers.dart';

ChannelEntity _channel({
  required int id,
  required String name,
  String? group,
  StreamQuality quality = StreamQuality.hd,
  MediaLanguage language = MediaLanguage.spanish,
}) => ChannelEntity(
  id: id,
  playlistId: 1,
  name: name,
  url: 'http://example.com/$id.m3u8',
  category: MediaCategory.sports,
  language: language,
  rawGroupTitle: group,
  quality: quality,
);

void main() {
  group('rankLiveSports', () {
    test('keeps only channels that match a known competition', () {
      final ranked = rankLiveSports([
        _channel(id: 1, name: 'Movistar LaLiga'),
        _channel(id: 2, name: 'Canal Cocina'),
        _channel(id: 3, name: 'Teletienda Deportes'),
      ]);

      expect(ranked, hasLength(1));
      expect(ranked.single.competition, 'LaLiga');
    });

    test('ranks bigger competitions above smaller ones', () {
      final ranked = rankLiveSports([
        _channel(id: 1, name: 'Golf Channel'),
        _channel(id: 2, name: 'Movistar Champions League'),
      ]);

      expect(ranked.first.competition, 'Champions League');
      expect(ranked.last.competition, 'Golf');
    });

    test('prefers higher quality within the same competition tier', () {
      final ranked = rankLiveSports([
        _channel(id: 1, name: 'NBA League Pass', quality: StreamQuality.hd),
        _channel(
          id: 2,
          name: 'F1 Live',
          quality: StreamQuality.uhd,
        ),
      ]);

      // NBA outranks Fórmula 1 by tier, but only by 10 points; 4K adds 6, so
      // the tier still wins. This pins that ordering deliberately.
      expect(ranked.first.competition, 'NBA');
    });

    test('promotes the preferred language', () {
      final ranked = rankLiveSports([
        _channel(
          id: 1,
          name: 'Premier League HD',
          language: MediaLanguage.english,
        ),
        _channel(
          id: 2,
          name: 'Premier League ES',
          language: MediaLanguage.spanish,
        ),
      ], preferred: MediaLanguage.spanish);

      // Same competition, so only one survives — and it must be the Spanish
      // one, because the preference outweighs list order.
      expect(ranked, hasLength(1));
      expect(ranked.single.channel.language, MediaLanguage.spanish);
    });

    test('shows each competition only once', () {
      final ranked = rankLiveSports([
        for (var i = 0; i < 6; i++) _channel(id: i, name: 'LaLiga TV $i'),
        _channel(id: 99, name: 'NBA TV'),
      ]);

      expect(ranked.map((e) => e.competition).toSet(), {'LaLiga', 'NBA'});
    });

    test('matches the competition inside the group title too', () {
      final ranked = rankLiveSports([
        _channel(id: 1, name: 'M+ Deportes 3', group: 'ES | MOTOGP'),
      ]);

      expect(ranked.single.competition, 'MotoGP');
    });

    test('respects the limit', () {
      final ranked = rankLiveSports([
        _channel(id: 1, name: 'LaLiga'),
        _channel(id: 2, name: 'NBA'),
        _channel(id: 3, name: 'NFL'),
      ], limit: 2);

      expect(ranked, hasLength(2));
    });

    test('returns nothing for an empty channel list', () {
      expect(rankLiveSports(const []), isEmpty);
    });
  });
}
