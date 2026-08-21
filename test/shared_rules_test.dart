import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/services/language_classifier.dart';

import '../tool/gen_shared_rules.dart';

void main() {
  Map<String, dynamic> readJson(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

  test('categories.json lists adult and kids before entertainment', () {
    final order = (readJson('shared/rules/categories.json')['order'] as List)
        .map((e) => (e as Map<String, dynamic>)['category'] as String)
        .toList();

    // classify() returns the first match, so the specific buckets have to be
    // checked before the catch-all ones.
    expect(order.indexOf('kids'), lessThan(order.indexOf('entertainment')));
    expect(order.indexOf('adult'), 0);
    expect(order.last, 'entertainment');
  });

  test('languages.json preserves the order the classifier depends on', () {
    final json = readJson('shared/rules/languages.json');

    final countryWords = (json['countryWords'] as List)
        .map((e) => (e as Map<String, dynamic>)['word'] as String)
        .toList();
    // Spanish country words are scanned before English ones, so a title
    // naming both resolves to Spanish.
    expect(countryWords.indexOf('espana'), lessThan(countryWords.indexOf('usa')));

    // Accented duplicates are deliberate: the country-word scan runs on the
    // raw lowercased text, which has not been accent-stripped.
    expect(countryWords, containsAll(['espana', 'españa', 'mexico', 'méxico']));

    final codeTags = (json['codeTags'] as List)
        .map((e) => (e as Map<String, dynamic>)['word'] as String)
        .toList();
    expect(codeTags, hasLength(greaterThan(30)));
    // `ar` is Spanish (Argentina) as a code tag, not Arabic.
    final ar = (json['codeTags'] as List).firstWhere(
      (e) => (e as Map<String, dynamic>)['word'] == 'ar',
    ) as Map<String, dynamic>;
    expect(ar['language'], 'spanish');
  });

  test('the generated Dart file is up to date', () {
    final expected = generateRulesSource(
      readJson('shared/rules/categories.json'),
      readJson('shared/rules/languages.json'),
    );
    final actual =
        File('lib/data/services/classification_rules.g.dart').readAsStringSync();

    expect(
      actual,
      expected,
      reason:
          'classification_rules.g.dart is stale. '
          'Run: dart run tool/gen_shared_rules.dart',
    );
  });

  test('every shared fixture case classifies as documented', () {
    const classifier = LanguageClassifier();
    final cases =
        readJson('shared/fixtures/tvg-id-shapes.json')['cases'] as List;

    expect(cases, isNotEmpty);

    for (final entry in cases) {
      final row = entry as Map<String, dynamic>;
      final actual = classifier.classify(
        title: row['title'] as String,
        groupTitle: row['groupTitle'] as String?,
        tvgId: row['tvgId'] as String?,
        tvgLanguage: row['tvgLanguage'] as String?,
      );
      expect(
        actual.name,
        row['expectedLanguage'],
        reason: 'case "${row['title']}" (tvg-id ${row['tvgId']})',
      );
    }
  });
}
