import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/services/category_classifier.dart';
import 'package:free_iptv_player/data/services/language_classifier.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';

void main() {
  group('LanguageClassifier', () {
    const classifier = LanguageClassifier();

    test('reads an explicit tvg-language attribute first', () {
      expect(
        classifier.classify(title: 'Some Channel', tvgLanguage: 'fr'),
        MediaLanguage.french,
      );
    });

    test('reads a |ES| style tag', () {
      expect(
        classifier.classify(title: '|ES| Movistar LaLiga'),
        MediaLanguage.spanish,
      );
      expect(
        classifier.classify(title: '[EN] Sky Sports'),
        MediaLanguage.english,
      );
      expect(
        classifier.classify(title: '(FR) Canal+'),
        MediaLanguage.french,
      );
    });

    test('reads an ES: prefix', () {
      expect(
        classifier.classify(title: 'ES: Telecinco'),
        MediaLanguage.spanish,
      );
    });

    test('reads a tvg-id country suffix', () {
      expect(
        classifier.classify(title: 'BBC One', tvgId: 'bbcone.uk'),
        MediaLanguage.english,
      );
      expect(
        classifier.classify(title: 'Rai 1', tvgId: 'rai1.it'),
        MediaLanguage.italian,
      );
    });

    test('reads a country word from the group title', () {
      expect(
        classifier.classify(title: 'Canal 5', groupTitle: 'Mexico | General'),
        MediaLanguage.spanish,
      );
      expect(
        classifier.classify(title: 'Globo', groupTitle: 'Brasil'),
        MediaLanguage.portuguese,
      );
    });

    test('detects Arabic script directly', () {
      expect(
        classifier.classify(title: 'قناة الجزيرة'),
        MediaLanguage.arabic,
      );
    });

    test('falls back to language-specific stop words', () {
      expect(
        classifier.classify(title: 'Canal de Noticias 24h'),
        MediaLanguage.spanish,
      );
      expect(
        classifier.classify(title: 'Morning News Live'),
        MediaLanguage.english,
      );
    });

    test('returns unknown when there is no signal at all', () {
      expect(classifier.classify(title: 'Zeta 7'), MediaLanguage.unknown);
    });

    test('matches whole words only', () {
      // "ar" (Argentina) must not fire inside "Arena".
      expect(
        classifier.classify(title: 'Sky Sport Arena'),
        isNot(MediaLanguage.spanish),
      );
    });

    test('prefers an explicit tag over a stop word elsewhere', () {
      // The title says "news" (English) but the tag says French.
      expect(
        classifier.classify(title: '|FR| Business news'),
        MediaLanguage.french,
      );
    });
  });

  group('CategoryClassifier', () {
    const classifier = CategoryClassifier();

    test('maps common Spanish group titles', () {
      expect(
        classifier.classify(groupTitle: 'ES| DEPORTES'),
        MediaCategory.sports,
      );
      expect(
        classifier.classify(groupTitle: 'Noticias · Nacional'),
        MediaCategory.news,
      );
      expect(
        classifier.classify(groupTitle: 'Cine · Estrenos'),
        MediaCategory.movies,
      );
      expect(
        classifier.classify(groupTitle: 'Infantil'),
        MediaCategory.kids,
      );
      expect(
        classifier.classify(groupTitle: 'Documental · Natura'),
        MediaCategory.documentary,
      );
    });

    test('maps English group titles', () {
      expect(classifier.classify(groupTitle: 'Sports HD'), MediaCategory.sports);
      expect(classifier.classify(groupTitle: 'Kids'), MediaCategory.kids);
      expect(classifier.classify(groupTitle: 'Movies 4K'), MediaCategory.movies);
    });

    test('survives emoji and punctuation noise', () {
      expect(
        classifier.classify(groupTitle: '🇪🇸 ** DEPORTES ** | LaLiga'),
        MediaCategory.sports,
      );
    });

    test('falls back to the channel name when there is no group', () {
      expect(
        classifier.classify(name: 'Eurosport 2'),
        MediaCategory.sports,
      );
    });

    test('prefers the more specific bucket', () {
      // Kids is checked before entertainment, so a mixed label lands on kids.
      expect(
        classifier.classify(groupTitle: 'Infantil / Entretenimiento'),
        MediaCategory.kids,
      );
    });

    test('returns other when nothing matches', () {
      expect(classifier.classify(groupTitle: 'Zeta'), MediaCategory.other);
      expect(classifier.classify(), MediaCategory.other);
    });

    test('normalize strips accents, case and punctuation', () {
      expect(
        CategoryClassifier.normalize('Películas — Acción (2024)'),
        'peliculas accion 2024',
      );
    });
  });

  _realWorldRegressions();
}

/// Regressions found by importing a real 336-channel iptv-org playlist.
///
/// Every case here silently mangled a third of that list before it was fixed.
void _realWorldRegressions() {
  const classifier = LanguageClassifier();

  group('real-world tvg-id shapes', () {
    test('ignores a quality qualifier after @', () {
      // `3CatInfo.es@SD` used to yield unknown because the suffix parsed as
      // "es@SD" rather than "es".
      expect(
        classifier.classify(title: '3CatInfo', tvgId: '3CatInfo.es@SD'),
        MediaLanguage.spanish,
      );
    });

    test('prefers the @feed language over the origin country', () {
      // The Spanish feed of a German-origin brand is Spanish, not German.
      expect(
        classifier.classify(title: 'Bob Esponja', tvgId: 'BobEsponja.de@ES'),
        MediaLanguage.spanish,
      );
      expect(
        classifier.classify(title: 'Andromeda', tvgId: 'Andromeda.us@Spain'),
        MediaLanguage.spanish,
      );
      expect(
        classifier.classify(
          title: 'France 24 Español',
          tvgId: 'France24.fr@Spanish',
        ),
        MediaLanguage.spanish,
      );
    });

    test('reads a run-together compound feed', () {
      expect(
        classifier.classify(
          title: 'EWTN Spain & Latin America',
          tvgId: 'EWTN.us@SpainLatinAmerica',
        ),
        MediaLanguage.spanish,
      );
    });

    test('falls back to the origin country when the feed says nothing', () {
      expect(
        classifier.classify(title: 'KTO', tvgId: 'KTO.fr@SD'),
        MediaLanguage.french,
      );
    });

    test('trims a trailing index off the country', () {
      expect(
        classifier.classify(title: 'La 1', tvgId: 'la1.es2'),
        MediaLanguage.spanish,
      );
    });
  });

  group('group titles are not language evidence', () {
    test('an English category label does not make a channel English', () {
      // iptv-org writes every group title in English. Reading stop words out
      // of them labelled every Spanish news channel as English.
      expect(
        classifier.classify(
          title: '3Cat Exclusiu 1',
          groupTitle: 'News;Public',
        ),
        isNot(MediaLanguage.english),
      );
      expect(
        classifier.classify(title: 'Telecinco', groupTitle: 'Movies;Series'),
        isNot(MediaLanguage.english),
      );
    });

    test('but a country word in the group title still counts', () {
      expect(
        classifier.classify(title: 'Canal 5', groupTitle: 'Mexico'),
        MediaLanguage.spanish,
      );
    });
  });
}
