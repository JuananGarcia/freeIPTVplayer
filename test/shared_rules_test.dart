import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
}
