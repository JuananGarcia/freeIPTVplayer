import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/error/failures.dart';
import 'package:free_iptv_player/data/services/m3u_parser_service.dart';
import 'package:free_iptv_player/domain/entities/channel_entity.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';

void main() {
  const parser = M3uParserService();

  group('header handling', () {
    test('rejects empty content', () {
      expect(() => parser.parse(''), throwsA(isA<ParseFailure>()));
      expect(() => parser.parse('   \n\n  '), throwsA(isA<ParseFailure>()));
    });

    test('rejects content with no playable entries', () {
      expect(
        () => parser.parse('#EXTM3U\n# just a comment\n'),
        throwsA(isA<ParseFailure>()),
      );
    });

    test('reads x-tvg-url from the header line', () {
      final result = parser.parse('''
#EXTM3U x-tvg-url="http://epg.example.com/guide.xml"
#EXTINF:-1,Canal Uno
http://stream.example.com/1
''');
      expect(
        result.playlistAttributes['x-tvg-url'],
        'http://epg.example.com/guide.xml',
      );
    });

    test('tolerates a missing #EXTM3U header when entries parse', () {
      final result = parser.parse('''
#EXTINF:-1,Canal Uno
http://stream.example.com/1
''');
      expect(result.entries, hasLength(1));
    });

    test('strips a UTF-8 BOM', () {
      final result = parser.parse(
        '﻿#EXTM3U\n#EXTINF:-1,Canal\nhttp://a.example/1',
      );
      expect(result.entries.single.title, 'Canal');
    });

    test('handles CRLF line endings', () {
      final result = parser.parse(
        '#EXTM3U\r\n#EXTINF:-1,Canal\r\nhttp://a.example/1\r\n',
      );
      expect(result.entries.single.url, 'http://a.example/1');
    });
  });

  group('attribute extraction', () {
    test('reads tvg-id, tvg-name, tvg-logo, group-title and duration', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 tvg-id="la1.es" tvg-name="La 1" tvg-logo="http://cdn/la1.png" group-title="Generalistas",La 1 HD
http://stream.example.com/la1
''');
      final entry = result.entries.single;
      expect(entry.tvgId, 'la1.es');
      expect(entry.tvgName, 'La 1');
      expect(entry.logoUrl, 'http://cdn/la1.png');
      expect(entry.groupTitle, 'Generalistas');
      // -1 means "no known duration".
      expect(entry.duration, isNull);
    });

    test('accepts single-quoted and unquoted attribute values', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 tvg-id='bbc.uk' group-title=News,BBC One
http://stream.example.com/bbc
''');
      final entry = result.entries.single;
      expect(entry.tvgId, 'bbc.uk');
      expect(entry.groupTitle, 'News');
    });

    test('keeps commas that belong to the title', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Cine",Solo en casa, otra vez
http://stream.example.com/a.mp4
''');
      expect(result.entries.single.title, 'Solo en casa, otra vez');
    });

    test('parses a positive duration into a Duration', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:7325 group-title="VOD",Una película
http://stream.example.com/film.mp4
''');
      expect(result.entries.single.duration, const Duration(seconds: 7325));
    });

    test('falls back to tvg-name when the title is empty', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 tvg-name="Canal Sin Nombre",
http://stream.example.com/x
''');
      expect(result.entries.single.title, 'Canal Sin Nombre');
    });

    test('reads #EXTGRP as a group override', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Canal
#EXTGRP:Deportes
http://stream.example.com/x
''');
      expect(result.entries.single.groupTitle, 'Deportes');
      expect(result.entries.single.category, MediaCategory.sports);
    });

    test('captures #EXTVLCOPT headers', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Canal
#EXTVLCOPT:http-user-agent=MiAgente/1.0
#EXTVLCOPT:http-referrer=http://portal.example
http://stream.example.com/x
''');
      expect(result.entries.single.headers, {
        'User-Agent': 'MiAgente/1.0',
        'Referer': 'http://portal.example',
      });
    });

    test('captures #EXTHTTP JSON headers', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Canal
#EXTHTTP:{"User-Agent":"Otro/2.0","Cookie":"a=b"}
http://stream.example.com/x
''');
      expect(result.entries.single.headers['User-Agent'], 'Otro/2.0');
      expect(result.entries.single.headers['Cookie'], 'a=b');
    });
  });

  group('kind classification', () {
    test('a -1 duration HLS stream is live', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Deportes",DAZN 1
http://stream.example.com/dazn/index.m3u8
''');
      expect(result.entries.single.kind, MediaKind.live);
    });

    test('a file-extension URL is a movie', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Cine",Fractura Solar
http://vod.example.com/movies/fractura.mkv
''');
      expect(result.entries.single.kind, MediaKind.movie);
    });

    test('a SxxExx title is a series episode', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Series",Puerto Ambar S03E04 Marea baja
http://vod.example.com/pa-s03e04.mp4
''');
      final entry = result.entries.single;
      expect(entry.kind, MediaKind.series);
      expect(entry.seriesTitle, 'Puerto Ambar');
      expect(entry.seasonNumber, 3);
      expect(entry.episodeNumber, 4);
      expect(entry.episodeTitle, 'Marea baja');
    });

    test('recognises the 2x05 episode form', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Frecuencia 2x05 El eco
http://vod.example.com/f-2x05.mp4
''');
      final entry = result.entries.single;
      expect(entry.seasonNumber, 2);
      expect(entry.episodeNumber, 5);
      expect(entry.seriesTitle, 'Frecuencia');
    });

    test('recognises the Spanish Temporada/Capítulo form', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Kald Temporada 4 Capitulo 12
http://vod.example.com/kald.mp4
''');
      final entry = result.entries.single;
      expect(entry.kind, MediaKind.series);
      expect(entry.seasonNumber, 4);
      expect(entry.episodeNumber, 12);
    });

    test('an Xtream /series/ path is a series even without SxxExx', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Algo
http://portal.example.com:8080/series/user/pass/12345.mkv
''');
      expect(result.entries.single.kind, MediaKind.series);
    });

    test('a live film channel in a Cine group stays live', () {
      // Regression: "Movistar Estrenos" is a live channel whose group-title
      // says "Cine". Group text alone must not promote it to a movie.
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Cine · Estrenos",Movistar Estrenos
http://stream.example.com/estrenos/index.m3u8
''');
      expect(result.entries.single.kind, MediaKind.live);
    });

    test('a "Series" group title alone does not make a live channel a series',
        () {
      // Regression from a real iptv-org import: aggregators use "Series" as a
      // *genre* on live channels, which filled the VOD library with 29
      // phantom series on a country list containing none.
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 tvg-id="3CatPlatsbruts.es@SD" group-title="Classic;Comedy;Public;Series",3Cat Plats bruts
http://stream.example.com/platsbruts/index.m3u8
''');
      expect(result.entries.single.kind, MediaKind.live);
      expect(result.episodes, isEmpty);
    });

    test('a long positive duration marks VOD', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:5400,Documental largo
http://vod.example.com/doc
''');
      expect(result.entries.single.kind, MediaKind.movie);
    });
  });

  group('quality and title cleanup', () {
    test('extracts quality and strips it from the display name', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Deportes",Movistar LaLiga 4K
http://stream.example.com/1
#EXTINF:-1 group-title="Deportes",Gol Play (HD)
http://stream.example.com/2
''');
      expect(result.entries[0].quality, StreamQuality.uhd);
      expect(result.entries[0].title, 'Movistar LaLiga');
      expect(result.entries[1].quality, StreamQuality.hd);
      expect(result.entries[1].title, 'Gol Play');
    });

    test('extracts the release year', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Cine",Fractura Solar (2025)
http://vod.example.com/f.mp4
''');
      expect(result.entries.single.year, 2025);
    });
  });

  group('robustness', () {
    test('collapses duplicate URLs, keeping the first', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Primero
http://stream.example.com/same
#EXTINF:-1,Segundo
http://stream.example.com/same
''');
      expect(result.entries, hasLength(1));
      expect(result.entries.single.title, 'Primero');
    });

    test('counts an #EXTINF with no URL as malformed but keeps going', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,Huérfano
#EXTINF:-1,Bueno
http://stream.example.com/ok
''');
      expect(result.malformedLines, 1);
      expect(result.entries, hasLength(1));
      expect(result.entries.single.title, 'Bueno');
    });

    test('accepts a bare URL with no #EXTINF', () {
      final result = parser.parse('''
#EXTM3U
http://stream.example.com/canal_uno.m3u8
''');
      expect(result.entries.single.title, 'canal uno');
    });

    test('ignores unknown # directives', () {
      final result = parser.parse('''
#EXTM3U
#PLAYLIST:Mi lista
#EXTINF:-1,Canal
#SOMETHING-ELSE:whatever
http://stream.example.com/1
''');
      expect(result.entries, hasLength(1));
    });

    test('preserves source order in sortIndex', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1,A
http://a.example/1
#EXTINF:-1,B
http://a.example/2
#EXTINF:-1,C
http://a.example/3
''');
      expect(
        result.entries.map((e) => e.sortIndex).toList(),
        [0, 1, 2],
      );
    });

    test('partitions entries into channels, movies and episodes', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 group-title="Deportes",DAZN
http://stream.example.com/dazn.m3u8
#EXTINF:-1 group-title="Cine",Vento Nero
http://vod.example.com/vento.mp4
#EXTINF:-1 group-title="Series",Kald S01E01 Piloto
http://vod.example.com/kald.mp4
''');
      expect(result.channels, hasLength(1));
      expect(result.movies, hasLength(1));
      expect(result.episodes, hasLength(1));
    });
  });

  group('classification integration', () {
    test('assigns category and language together', () {
      final result = parser.parse('''
#EXTM3U
#EXTINF:-1 tvg-id="france24.fr" group-title="Noticias",France 24
http://stream.example.com/f24
''');
      final entry = result.entries.single;
      expect(entry.category, MediaCategory.news);
      expect(entry.language, MediaLanguage.french);
    });
  });
}
