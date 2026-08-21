// Generates lib/data/services/classification_rules.g.dart from the shared
// JSON rule files, so that the Dart tables stay `const` — the classifiers are
// constructed as `const` defaults in m3u_parser_service.dart and cannot become
// runtime-loaded without rippling through the whole tree.
//
// Run: dart run tool/gen_shared_rules.dart
import 'dart:convert';
import 'dart:io';

const _output = 'lib/data/services/classification_rules.g.dart';

void main() {
  Map<String, dynamic> read(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

  final source = generateRulesSource(
    read('shared/rules/categories.json'),
    read('shared/rules/languages.json'),
  );
  File(_output).writeAsStringSync(source);
  stdout.writeln('wrote $_output');
}

/// Renders the generated Dart source. Pure, so the test can compare it against
/// what is on disk without writing anything.
String generateRulesSource(
  Map<String, dynamic> categories,
  Map<String, dynamic> languages,
) {
  final out = StringBuffer()
    ..writeln('// GENERATED FILE — DO NOT EDIT BY HAND.')
    ..writeln('//')
    ..writeln('// Source: shared/rules/categories.json, shared/rules/languages.json')
    ..writeln('// Regenerate: dart run tool/gen_shared_rules.dart')
    ..writeln('//')
    ..writeln('// These tables are shared, as data, with the native Apple TV and')
    ..writeln('// Tizen/webOS clients. Order is significant: every classifier returns')
    ..writeln('// the first match.')
    ..writeln()
    ..writeln("import '../../domain/entities/media_category.dart';")
    ..writeln("import '../../domain/entities/media_language.dart';")
    ..writeln();

  out
    ..writeln('/// Category keywords, most specific bucket first.')
    ..writeln('const List<(MediaCategory, List<String>)> kCategoryKeywords = [');
  for (final entry in categories['order'] as List) {
    final row = entry as Map<String, dynamic>;
    out.writeln('  (');
    out.writeln('    MediaCategory.${row['category']},');
    out.writeln('    [');
    for (final keyword in row['keywords'] as List) {
      out.writeln("      ${_literal(keyword as String)},");
    }
    out.writeln('    ],');
    out.writeln('  ),');
  }
  out
    ..writeln('];')
    ..writeln();

  const tables = {
    'countryWords': (
      'kCountryWords',
      'Country / region words mapped to the language they imply.',
    ),
    'codeTags': (
      'kCodeTags',
      'ISO-ish tags as they appear in `|ES|`, `[EN]`, `(FR)` or a tvg-id suffix.',
    ),
    'stopWords': (
      'kStopWords',
      "Words that only really occur in one language's programme titles.",
    ),
  };

  for (final MapEntry(key: jsonKey, value: (name, doc)) in tables.entries) {
    out
      ..writeln('/// $doc')
      ..writeln('///')
      ..writeln('/// Iteration order is insertion order, and it is significant.')
      ..writeln('const Map<String, MediaLanguage> $name = {');
    for (final entry in languages[jsonKey] as List) {
      final row = entry as Map<String, dynamic>;
      out.writeln(
        '  ${_literal(row['word'] as String)}: '
        'MediaLanguage.${row['language']},',
      );
    }
    out
      ..writeln('};')
      ..writeln();
  }

  return out.toString();
}

/// Single-quoted Dart string literal, escaping only what has to be escaped.
String _literal(String value) {
  final escaped = value.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
  return "'$escaped'";
}
