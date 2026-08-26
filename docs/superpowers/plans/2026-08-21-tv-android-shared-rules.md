# Televisores: contrato compartido y Android TV — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Extraer las reglas de clasificación a un contrato compartido con los futuros clientes nativos, y hacer que la app Flutter se instale y se maneje enteramente con mando en Android TV, Google TV y Fire TV.

**Architecture:** Dos fases. La fase 0 mueve las listas de palabras clave de `CategoryClassifier` y `LanguageClassifier` a JSON en `shared/rules/`, desde donde un generador produce tablas `const` de Dart — así los constructores siguen siendo `const` y los tests existentes no se tocan. La fase A añade `DeviceClass` como eje ortogonal al ancho de pantalla, convierte toda la superficie interactiva de hover a foco mediante `FocusableActionDetector`, y añade el empaquetado leanback.

**Tech Stack:** Flutter 3.41.6, Dart 3.11.4, Riverpod 2.6, `FocusableActionDetector` / `FocusTraversalGroup`, MethodChannel a Kotlin, Gradle/AndroidManifest.

**Spec:** `docs/superpowers/specs/2026-08-21-tv-platforms-design.md`

## Global Constraints

- **Ninguna regresión de comportamiento en la fase 0.** `test/classifiers_test.dart` debe pasar **sin modificar una sola línea**. Es la prueba de que la extracción no alteró la clasificación.
- **Los constructores de los clasificadores siguen siendo `const`.** `m3u_parser_service.dart:103-104` los usa como valores por defecto `const` de parámetros; `repository_providers.dart:29,33` los construye `const`. Perder `const` propaga cambios por todo el árbol y rompe los tests. **De ahí el codegen en lugar de carga de asset en runtime**, que es una corrección deliberada a la línea del spec que decía «Flutter lo declara como asset».
- **El orden de iteración es semántico.** `CategoryClassifier.classify` y `LanguageClassifier.classify` devuelven la **primera** coincidencia. Por eso el JSON usa **arrays de pares y nunca objetos**: `JSONSerialization` de Swift no preserva el orden de las claves de un diccionario, y el subproyecto B clasificaría distinto en silencio.
- **La extracción es byte-fiel.** Las listas se copian verbatim, duplicados acentuados incluidos (`espana`/`españa`, `mexico`/`méxico`, `espanol`/`español`).
- **No arreglar `+18` en este plan.** El keyword `'+18'` de `MediaCategory.adult` está muerto: `normalize()` sustituye todo lo que no sea `[a-z0-9\s]` por espacios, así que `normalized.contains('+18')` nunca puede ser cierto. Es un fallo preexistente. Arreglarlo aquí haría que la extracción dejase de ser demostrablemente neutra. Se anota en `shared/rules/m3u-grammar.md` como deuda conocida.
- **Un solo APK** sirve para móvil y televisor. La orientación se bloquea desde Dart según `DeviceClass`, nunca en el manifest.
- **Todo `uses-feature` de televisor lleva `required="false"`**, o Google Play excluiría los móviles.
- Los textos de interfaz van en **español**, como el resto de la app.
- Comentarios de código en **inglés**, como el resto del repositorio.

---

## Estructura de ficheros

**Fase 0 — contrato compartido**

| Fichero | Responsabilidad |
|---|---|
| `shared/rules/categories.json` | crear · listas de keywords por categoría, orden significativo |
| `shared/rules/languages.json` | crear · `countryWords`, `codeTags`, `stopWords` como arrays de pares |
| `shared/rules/m3u-grammar.md` | crear · las reglas no obvias del parseo, normativas para los tres clientes |
| `shared/fixtures/README.md` | crear · cómo se generan y para qué sirven las fixtures |
| `tool/gen_shared_rules.dart` | crear · genera el Dart `const` desde el JSON |
| `lib/data/services/classification_rules.g.dart` | crear (generado) · tablas `const` |
| `lib/data/services/category_classifier.dart` | modificar · `_keywords` pasa a referenciar el generado |
| `lib/data/services/language_classifier.dart` | modificar · los tres mapas pasan a referenciar el generado |
| `test/shared_rules_test.dart` | crear · el generado está al día y coincide con el JSON |

**Fase A — Android TV**

| Fichero | Responsabilidad |
|---|---|
| `lib/core/platform/device_class.dart` | crear · enum + detección + fallback puro |
| `lib/presentation/providers/platform_providers.dart` | crear · `deviceClassProvider` |
| `android/app/src/main/kotlin/.../MainActivity.kt` | modificar · MethodChannel que consulta `PackageManager` |
| `lib/core/widgets/focusable.dart` | crear · `Focusable` + `InteractionState` |
| `lib/core/widgets/focus_ring.dart` | crear · anillo de foco para lo que no tiene tratamiento propio |
| `lib/core/widgets/tv_safe_area.dart` | crear · márgenes de overscan |
| `lib/core/widgets/hover_scale.dart` | modificar · `_hovered` → `_active = hovered \|\| focused` |
| `lib/presentation/widgets/media_cards.dart` | modificar · las tres tarjetas, enfocables |
| `lib/presentation/widgets/carousel_row.dart` | modificar · `cacheExtent` y grupo de traversal en TV |
| `lib/presentation/shell/app_rail.dart` | modificar · items enfocables |
| `lib/presentation/shell/app_shell.dart` | modificar · rail forzado en TV, overscan, `PopScope` |
| `lib/presentation/screens/player/widgets/player_controls.dart` | modificar · botones y barra de progreso enfocables |
| `lib/presentation/screens/player/player_screen.dart` | modificar · teclas de mando, up/down cedidos al foco en TV |
| `android/app/src/main/AndroidManifest.xml` | modificar · leanback, uses-feature, banner |
| `android/app/src/main/res/drawable-xhdpi/tv_banner.png` | crear · banner 320×180 |
| `test/device_class_test.dart` | crear · matriz del fallback |
| `test/tv_navigation_test.dart` | crear · recorrido de D-pad y BACK |
| `README.md` | modificar · instalación en TV y caducidades |

---

# Fase 0 — contrato compartido

### Task 1: Reglas de categorías en JSON y generador

**Files:**
- Create: `shared/rules/categories.json`
- Create: `tool/gen_shared_rules.dart`
- Create: `lib/data/services/classification_rules.g.dart` (generado, se commitea)
- Modify: `lib/data/services/category_classifier.dart:13-165`
- Test: `test/shared_rules_test.dart`

**Interfaces:**
- Consumes: `MediaCategory` de `lib/domain/entities/media_category.dart`.
- Produces: `const List<(MediaCategory, List<String>)> kCategoryKeywords` en `lib/data/services/classification_rules.g.dart`. La Task 2 añade a ese mismo fichero `kCountryWords`, `kCodeTags` y `kStopWords`, todos `const Map<String, MediaLanguage>`. `tool/gen_shared_rules.dart` expone `String generateRulesSource(Map<String, dynamic> categories, Map<String, dynamic> languages)` para que el test lo reutilice.

- [ ] **Step 1: Escribir el test que falla**

Crea `test/shared_rules_test.dart`. Comprueba las dos cosas que importan: que el JSON está bien formado y ordenado como espera el algoritmo, y que el fichero generado que hay en disco es exactamente el que produce el generador hoy (el guardián contra editar el `.g.dart` a mano o cambiar el JSON sin regenerar).

```dart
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
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/shared_rules_test.dart`
Expected: FAIL — `Error: Couldn't resolve the package 'tool/gen_shared_rules.dart'` o `FileSystemException` sobre `shared/rules/categories.json`. Cualquiera de los dos confirma que aún no existe nada.

- [ ] **Step 3: Escribir `shared/rules/categories.json`**

Copia las listas de `category_classifier.dart:13-165` **verbatim y en el mismo orden**. Nótese que `"+18"` se copia tal cual aunque esté muerto (ver Global Constraints).

```json
{
  "_comment": "Ordered most-specific first: kids before entertainment so that 'Infantil / Entretenimiento' lands on kids. classify() returns the first match, so reordering this array changes behaviour. Matching is done on the accent-stripped, lowercased form produced by normalize().",
  "order": [
    { "category": "adult", "keywords": ["adult", "adulto", "xxx", "+18", "porn", "erotic"] },
    { "category": "kids", "keywords": ["infantil", "kids", "ninos", "children", "cartoon", "dibujos", "anime", "disney", "nick", "boing", "clan", "baby", "junior"] },
    { "category": "sports", "keywords": ["deporte", "sport", "futbol", "football", "soccer", "laliga", "liga", "dazn", "eurosport", "motor", "motogp", "f1", "formula", "nba", "nfl", "tenis", "tennis", "golf", "ciclismo", "boxeo", "ufc", "wwe", "esports", "champions", "premier"] },
    { "category": "news", "keywords": ["noticia", "news", "info", "actualidad", "nachrichten", "journal", "cnn", "bbc news", "bloomberg", "euronews", "24h", "al jazeera", "sky news", "politic", "economia"] },
    { "category": "documentary", "keywords": ["documental", "documentary", "docu", "discovery", "nat geo", "natgeo", "national geographic", "history", "historia", "animal planet", "odisea", "arte", "ciencia", "science"] },
    { "category": "music", "keywords": ["musica", "music", "mtv", "vh1", "radio", "concierto", "concert", "hits", "pop", "rock"] },
    { "category": "series", "keywords": ["serie", "series", "tv show", "shows", "temporada", "season", "episodi"] },
    { "category": "movies", "keywords": ["cine", "movie", "pelicula", "film", "vod", "estreno", "premiere", "cinema", "hollywood", "accion", "terror", "thriller", "comedia", "drama", "romance"] },
    { "category": "entertainment", "keywords": ["entretenimiento", "entertainment", "general", "variedad", "variety", "reality", "lifestyle", "ocio", "talk", "generalista"] }
  ]
}
```

- [ ] **Step 4: Escribir el generador**

Crea `tool/gen_shared_rules.dart`. `generateRulesSource` es una función pura para que el test la llame sin tocar disco; `main` es el envoltorio que escribe el fichero.

```dart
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
```

- [ ] **Step 5: Crear un `languages.json` mínimo para que el generador arranque**

La Task 2 lo rellena. Por ahora, solo para que `generateRulesSource` no falle:

```json
{
  "countryWords": [],
  "codeTags": [],
  "stopWords": []
}
```

Guárdalo en `shared/rules/languages.json`.

- [ ] **Step 6: Generar y conectar el clasificador de categorías**

Run: `dart run tool/gen_shared_rules.dart`

Después, en `lib/data/services/category_classifier.dart`, sustituye todo el bloque `static const List<(MediaCategory, List<String>)> _keywords = [ ... ];` (líneas 13-165) por una referencia al generado, y añade el import. El resto del fichero —`classify`, `normalize`, `_accents`— no se toca.

```dart
import '../../domain/entities/media_category.dart';
import 'classification_rules.g.dart';
```

```dart
  /// Ordered most-specific first: `kids` before `entertainment` so that
  /// "Infantil / Entretenimiento" lands on kids.
  ///
  /// The table itself lives in `shared/rules/categories.json` and is shared
  /// with the native TV clients; see that file before reordering anything.
  static const List<(MediaCategory, List<String>)> _keywords =
      kCategoryKeywords;
```

- [ ] **Step 7: Verificar que el test nuevo pasa y que los antiguos no se han movido**

Run: `flutter test test/shared_rules_test.dart test/classifiers_test.dart`
Expected: PASS ambos. `classifiers_test.dart` sin modificar es la prueba de que la extracción fue neutra.

Run: `git diff --stat test/`
Expected: solo `test/shared_rules_test.dart` como fichero nuevo. Si `classifiers_test.dart` aparece modificado, deshaz el cambio y arregla la extracción.

- [ ] **Step 8: Commit**

```bash
git add shared/rules/categories.json shared/rules/languages.json \
        tool/gen_shared_rules.dart \
        lib/data/services/classification_rules.g.dart \
        lib/data/services/category_classifier.dart \
        test/shared_rules_test.dart
git commit -m "refactor: extrae las reglas de categorías a shared/rules

Las listas de palabras clave pasan a JSON, desde donde un generador produce
tablas const de Dart. Los clasificadores siguen siendo const, así que
m3u_parser_service y los tests existentes no cambian.

El JSON usa arrays y no objetos porque el orden es semántico y
JSONSerialization de Swift no preserva el orden de las claves."
```

### Task 2: Reglas de idioma en JSON

**Files:**
- Modify: `shared/rules/languages.json`
- Modify: `lib/data/services/language_classifier.dart:14-152`
- Modify: `lib/data/services/classification_rules.g.dart` (regenerado)
- Test: `test/shared_rules_test.dart`

**Interfaces:**
- Consumes: `generateRulesSource` de la Task 1; `MediaLanguage` de `lib/domain/entities/media_language.dart`.
- Produces: `kCountryWords`, `kCodeTags`, `kStopWords`, todos `const Map<String, MediaLanguage>` con el orden de inserción del JSON.

- [ ] **Step 1: Escribir el test que falla**

Añade a `test/shared_rules_test.dart`, dentro de `main()`. El caso de `uk` es el que importa: aparece en `countryWords` como inglés y también en `codeTags`, y el algoritmo depende de cuál se consulte primero.

```dart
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
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/shared_rules_test.dart`
Expected: FAIL — `Expected: a value greater than <30>` o un `StateError` de `firstWhere`, porque los arrays están vacíos desde la Task 1.

- [ ] **Step 3: Rellenar `shared/rules/languages.json`**

Copia los tres mapas de `language_classifier.dart:14-152` **verbatim y en orden**, convirtiendo cada par a `{"word": ..., "language": ...}`. Los duplicados acentuados se conservan.

```json
{
  "_comment": "Order is significant: classify() scans these in order and returns the first match. Arrays, not objects, because Swift's JSONSerialization does not preserve dictionary key order. Accented duplicates are deliberate — the country-word scan runs on raw lowercased text that has not been accent-stripped.",
  "countryWords": [
    { "word": "espana", "language": "spanish" },
    { "word": "españa", "language": "spanish" },
    { "word": "spain", "language": "spanish" },
    { "word": "spanish", "language": "spanish" },
    { "word": "castellano", "language": "spanish" },
    { "word": "español", "language": "spanish" },
    { "word": "espanol", "language": "spanish" },
    { "word": "latino", "language": "spanish" },
    { "word": "latina", "language": "spanish" },
    { "word": "latam", "language": "spanish" },
    { "word": "mexico", "language": "spanish" },
    { "word": "méxico", "language": "spanish" },
    { "word": "argentina", "language": "spanish" },
    { "word": "colombia", "language": "spanish" },
    { "word": "chile", "language": "spanish" },
    { "word": "peru", "language": "spanish" },
    { "word": "venezuela", "language": "spanish" },
    { "word": "uruguay", "language": "spanish" },
    { "word": "ecuador", "language": "spanish" },
    { "word": "usa", "language": "english" },
    { "word": "united states", "language": "english" },
    { "word": "uk", "language": "english" },
    { "word": "england", "language": "english" },
    { "word": "british", "language": "english" },
    { "word": "ireland", "language": "english" },
    { "word": "canada", "language": "english" },
    { "word": "australia", "language": "english" },
    { "word": "english", "language": "english" },
    { "word": "ingles", "language": "english" },
    { "word": "inglés", "language": "english" },
    { "word": "france", "language": "french" },
    { "word": "francia", "language": "french" },
    { "word": "french", "language": "french" },
    { "word": "francais", "language": "french" },
    { "word": "français", "language": "french" },
    { "word": "frances", "language": "french" },
    { "word": "belgique", "language": "french" },
    { "word": "quebec", "language": "french" },
    { "word": "portugal", "language": "portuguese" },
    { "word": "brasil", "language": "portuguese" },
    { "word": "brazil", "language": "portuguese" },
    { "word": "portuguese", "language": "portuguese" },
    { "word": "portugues", "language": "portuguese" },
    { "word": "português", "language": "portuguese" },
    { "word": "italia", "language": "italian" },
    { "word": "italy", "language": "italian" },
    { "word": "italian", "language": "italian" },
    { "word": "italiano", "language": "italian" },
    { "word": "deutschland", "language": "german" },
    { "word": "germany", "language": "german" },
    { "word": "alemania", "language": "german" },
    { "word": "german", "language": "german" },
    { "word": "deutsch", "language": "german" },
    { "word": "austria", "language": "german" },
    { "word": "schweiz", "language": "german" },
    { "word": "arabic", "language": "arabic" },
    { "word": "arabe", "language": "arabic" },
    { "word": "árabe", "language": "arabic" },
    { "word": "maroc", "language": "arabic" },
    { "word": "egypt", "language": "arabic" },
    { "word": "qatar", "language": "arabic" },
    { "word": "saudi", "language": "arabic" }
  ],
  "codeTags": [
    { "word": "es", "language": "spanish" },
    { "word": "esp", "language": "spanish" },
    { "word": "mx", "language": "spanish" },
    { "word": "ar", "language": "spanish" },
    { "word": "co", "language": "spanish" },
    { "word": "cl", "language": "spanish" },
    { "word": "pe", "language": "spanish" },
    { "word": "ve", "language": "spanish" },
    { "word": "en", "language": "english" },
    { "word": "eng", "language": "english" },
    { "word": "us", "language": "english" },
    { "word": "uk", "language": "english" },
    { "word": "gb", "language": "english" },
    { "word": "ca", "language": "english" },
    { "word": "au", "language": "english" },
    { "word": "ie", "language": "english" },
    { "word": "fr", "language": "french" },
    { "word": "fra", "language": "french" },
    { "word": "be", "language": "french" },
    { "word": "pt", "language": "portuguese" },
    { "word": "br", "language": "portuguese" },
    { "word": "it", "language": "italian" },
    { "word": "ita", "language": "italian" },
    { "word": "de", "language": "german" },
    { "word": "deu", "language": "german" },
    { "word": "ger", "language": "german" },
    { "word": "at", "language": "german" },
    { "word": "ch", "language": "german" },
    { "word": "sa", "language": "arabic" },
    { "word": "eg", "language": "arabic" },
    { "word": "ma", "language": "arabic" },
    { "word": "qa", "language": "arabic" }
  ],
  "stopWords": [
    { "word": "noticias", "language": "spanish" },
    { "word": "deportes", "language": "spanish" },
    { "word": "peliculas", "language": "spanish" },
    { "word": "películas", "language": "spanish" },
    { "word": "infantil", "language": "spanish" },
    { "word": "telediario", "language": "spanish" },
    { "word": "canal", "language": "spanish" },
    { "word": "news", "language": "english" },
    { "word": "sports", "language": "english" },
    { "word": "movies", "language": "english" },
    { "word": "kids", "language": "english" },
    { "word": "nouvelles", "language": "french" },
    { "word": "journal", "language": "french" },
    { "word": "chaine", "language": "french" },
    { "word": "chaîne", "language": "french" },
    { "word": "cinema", "language": "french" },
    { "word": "notícias", "language": "portuguese" },
    { "word": "desporto", "language": "portuguese" },
    { "word": "filmes", "language": "portuguese" },
    { "word": "criancas", "language": "portuguese" },
    { "word": "crianças", "language": "portuguese" },
    { "word": "notizie", "language": "italian" },
    { "word": "sportivo", "language": "italian" },
    { "word": "bambini", "language": "italian" },
    { "word": "nachrichten", "language": "german" },
    { "word": "kinder", "language": "german" },
    { "word": "sender", "language": "german" }
  ]
}
```

- [ ] **Step 4: Regenerar y conectar el clasificador de idioma**

Run: `dart run tool/gen_shared_rules.dart`

En `lib/data/services/language_classifier.dart`, sustituye los tres bloques `static const Map<String, MediaLanguage> _countryWords = {...}`, `_codeTags = {...}` y `_stopWords = {...}` (líneas 14-152) por referencias al generado. Añade el import. El resto del fichero —`classify`, `_fromTvgId`, `_fromExplicitTag`, `_fromToken`, `_containsWord`, `_isWordChar`, y los `RegExp`— no se toca.

```dart
import '../../domain/entities/media_language.dart';
import 'classification_rules.g.dart';
```

```dart
  /// Country / region words mapped to the language they imply.
  ///
  /// Table in `shared/rules/languages.json`, shared with the native TV
  /// clients. Iteration order is significant.
  static const Map<String, MediaLanguage> _countryWords = kCountryWords;

  /// ISO-ish tags that appear as `|ES|`, `[EN]`, `(FR)` or a `tvg-id` suffix.
  static const Map<String, MediaLanguage> _codeTags = kCodeTags;

  /// Words that only really occur in one language's programme titles.
  static const Map<String, MediaLanguage> _stopWords = kStopWords;
```

- [ ] **Step 5: Verificar**

Run: `flutter test test/shared_rules_test.dart test/classifiers_test.dart`
Expected: PASS. En particular los `_realWorldRegressions` de `classifiers_test.dart` —los del `tvg-id` con `@feed`— que son los que detectarían un orden mal copiado.

Run: `git diff --stat test/classifiers_test.dart`
Expected: sin salida. El fichero no se ha tocado.

- [ ] **Step 6: Commit**

```bash
git add shared/rules/languages.json \
        lib/data/services/classification_rules.g.dart \
        lib/data/services/language_classifier.dart \
        test/shared_rules_test.dart
git commit -m "refactor: extrae las reglas de idioma a shared/rules

Los tres mapas del clasificador de idioma pasan al JSON compartido. Se
conservan los duplicados acentuados y el orden de inserción, del que depende
que una lista española no acabe clasificada como inglesa."
```

### Task 3: Gramática M3U y fixtures compartidas

**Files:**
- Create: `shared/rules/m3u-grammar.md`
- Create: `shared/fixtures/README.md`
- Create: `shared/fixtures/tvg-id-shapes.json`
- Test: `test/shared_rules_test.dart`

**Interfaces:**
- Consumes: `LanguageClassifier` y `CategoryClassifier` ya conectados al JSON.
- Produces: `shared/fixtures/tvg-id-shapes.json`, el fichero de casos que los subproyectos B y C ejecutarán contra sus propias implementaciones. Forma: `{"cases": [{"title": …, "tvgId": …, "groupTitle": …, "expectedLanguage": …}]}`, donde `expectedLanguage` es el `.name` de `MediaLanguage`.

- [ ] **Step 1: Escribir el test que falla**

Este es el test que de verdad vale: recorre la fixture compartida y la pasa por el clasificador Dart. Los clientes nativos ejecutarán la misma fixture, y así las tres implementaciones quedan ancladas al mismo fichero.

Añade a `test/shared_rules_test.dart`:

```dart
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
      );
      expect(
        actual.name,
        row['expectedLanguage'],
        reason: 'case "${row['title']}" (tvg-id ${row['tvgId']})',
      );
    }
  });
```

Añade el import que necesita, arriba del fichero:

```dart
import 'package:free_iptv_player/data/services/language_classifier.dart';
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/shared_rules_test.dart --plain-name 'every shared fixture case'`
Expected: FAIL con `FileSystemException` — `shared/fixtures/tvg-id-shapes.json` no existe.

- [ ] **Step 3: Escribir la fixture**

Los casos vienen de los `_realWorldRegressions` de `test/classifiers_test.dart`, que son los que se descubrieron importando una lista real de 336 canales. Aquí se convierten en datos que los tres clientes comparten.

```json
{
  "_comment": "Real-world tvg-id shapes found by importing a 336-channel iptv-org playlist. Every case here silently mangled part of that list before it was fixed. All three clients (Flutter, Apple TV, Tizen/webOS) must run this fixture against their own implementation.",
  "cases": [
    { "title": "3CatInfo", "tvgId": "3CatInfo.es@SD", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "a quality qualifier after @ must not swallow the country" },
    { "title": "Bob Esponja", "tvgId": "BobEsponja.de@ES", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "the @feed language beats the origin country" },
    { "title": "Andromeda", "tvgId": "Andromeda.us@Spain", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "the feed may be a country word, not a code" },
    { "title": "France 24 Español", "tvgId": "France24.fr@Spanish", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "the feed may be a language word" },
    { "title": "EWTN Spain & Latin America", "tvgId": "EWTN.us@SpainLatinAmerica", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "run-together compound feed with no separator to split on" },
    { "title": "KTO", "tvgId": "KTO.fr@SD", "groupTitle": null, "expectedLanguage": "french",
      "why": "falls back to the origin country when the feed says nothing" },
    { "title": "La 1", "tvgId": "la1.es2", "groupTitle": null, "expectedLanguage": "spanish",
      "why": "a trailing index is trimmed off the country" },
    { "title": "3Cat Exclusiu 1", "tvgId": null, "groupTitle": "News;Public", "expectedLanguage": "unknown",
      "why": "iptv-org writes every group title in English; stop words there are not language evidence" },
    { "title": "Canal 5", "tvgId": null, "groupTitle": "Mexico | General", "expectedLanguage": "spanish",
      "why": "but a country word in the group title still counts" },
    { "title": "|ES| Movistar LaLiga", "tvgId": null, "groupTitle": null, "expectedLanguage": "spanish",
      "why": "explicit bracket tag" },
    { "title": "|FR| Business news", "tvgId": null, "groupTitle": null, "expectedLanguage": "french",
      "why": "an explicit tag beats a stop word elsewhere in the title" },
    { "title": "Sky Sport Arena", "tvgId": null, "groupTitle": null, "expectedLanguage": "unknown",
      "why": "whole-word matching only: 'ar' (Argentina) must not fire inside 'Arena'. Nothing else matches either — the stop word is 'sports' and the title says 'Sport' — so the honest answer is unknown. VERIFIED against the real classifier" },
    { "title": "قناة الجزيرة", "tvgId": null, "groupTitle": null, "expectedLanguage": "arabic",
      "why": "Arabic script is an unambiguous signal on its own" },
    { "title": "Zeta 7", "tvgId": null, "groupTitle": null, "expectedLanguage": "unknown",
      "why": "no signal at all" }
  ]
}
```

Nota para el implementador: el caso `Sky Sport Arena` espera `english` porque `sports` está en `stopWords` como inglés. Si al ejecutar el test alguno de estos valores no coincide, **la fixture está mal, no el clasificador** — corrige el `expectedLanguage` al valor real y comprueba que ese valor tenga sentido antes de darlo por bueno.

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/shared_rules_test.dart`
Expected: PASS. Si algún caso falla, arregla el `expectedLanguage` de la fixture según la nota del paso anterior.

- [ ] **Step 5: Escribir la gramática**

Crea `shared/rules/m3u-grammar.md`. Es prosa normativa, no datos, porque las reglas son condicionales y no tablas.

```markdown
# Gramática M3U — reglas normativas para los tres clientes

Este documento es normativo. Las tres implementaciones (Flutter, Apple TV,
Tizen/webOS) deben cumplirlo y verificarse contra `shared/fixtures/`.

## 1. El `tvg-id` se lee `Marca.<paísOrigen>@<feed>`

El **feed manda sobre el país de origen**. `BobEsponja.de@ES` es un canal en
español, no en alemán: la marca es de origen alemán pero el feed es el
español, y el feed es lo que el espectador oye. Leer esto al revés archivó un
tercio de una lista española bajo alemán e inglés.

El feed puede ser:
- un código ISO — `@ES`
- una palabra de país — `@Spain`
- una palabra de idioma — `@Spanish`
- un compuesto pegado sin separador — `@SpainLatinAmerica`
- un calificador de calidad que no dice nada del idioma — `@SD`, `@1080p`

En el último caso no casa nada y se cae al país de origen.

Para los compuestos pegados solo se hace búsqueda de subcadena con palabras de
**cinco caracteres o más**, para que códigos cortos como `es` o `us` no salten
dentro de una palabra ajena.

Del país de origen se recorta un índice final: `la1.es2` → `es`.

## 2. El `group-title` miente sobre el idioma

Los agregadores escriben los `group-title` en inglés independientemente del
idioma en que emita el canal: `News;Public`, `Movies;Series`. Por eso las
palabras características de idioma (`stopWords`) se buscan **solo en el
título**, nunca en el grupo.

Las palabras de país (`countryWords`) sí se buscan en ambos: `Mexico | General`
es evidencia legítima.

## 3. El `group-title` también miente sobre el tipo

El grupo dice `Series` y el contenido es una película, o al contrario. La
categoría se resuelve por el grupo primero y por el nombre del canal después,
pero el tipo (directo / película / serie) se decide por la forma del título y
de la URL, no por el grupo.

## 4. Las cabeceras HTTP van por flujo

Un `#EXTINF` puede llevar `#EXTVLCOPT:http-user-agent=…` y
`#EXTVLCOPT:http-referrer=…` en las líneas siguientes. Son **por flujo** y hay
que propagarlas hasta la petición de reproducción. No hacerlo produce 403
intermitentes que parecen fallos de red.

## 5. Normalización

La comparación de palabras clave de categoría se hace sobre una forma
normalizada: minúsculas, acentos eliminados, y todo lo que no sea `[a-z0-9\s]`
colapsado a espacios.

La búsqueda de palabras de país e idioma se hace sobre el texto **en
minúsculas pero sin quitar acentos**, y con coincidencia de palabra completa.
Por eso `languages.json` incluye duplicados acentuados (`espana` y `españa`):
son dos entradas porque el texto de entrada puede traer cualquiera de las dos.

Cada plataforma puede usar su propio plegado Unicode nativo para quitar
acentos; lo que debe coincidir es el resultado, verificado por fixture.

## Deuda conocida

- El keyword `+18` de la categoría `adult` está muerto: la normalización
  elimina el `+` antes de comparar, así que `contains('+18')` nunca es cierto.
  Se conserva en el JSON para que la extracción a `shared/rules/` fuese
  demostrablemente neutra. Arreglarlo es un cambio aparte, con su propio test.
```

- [ ] **Step 6: Escribir el README de fixtures**

Crea `shared/fixtures/README.md`:

```markdown
# Fixtures compartidas

Casos de prueba que **las tres implementaciones** ejecutan contra su propio
clasificador. Son el mecanismo que evita que Flutter, Apple TV y Tizen/webOS
clasifiquen el mismo canal de tres maneras distintas.

| Fichero | Qué cubre | Quién lo ejecuta hoy |
|---|---|---|
| `tvg-id-shapes.json` | formas reales de `tvg-id` y evidencia de idioma | `test/shared_rules_test.dart` |

## Añadir un caso

1. Añádelo a `tvg-id-shapes.json` con un `why` que explique qué regla ilustra.
2. Ejecuta `flutter test test/shared_rules_test.dart`.
3. Si falla, decide si el fallo es del `expectedLanguage` o del clasificador
   antes de tocar nada.
4. Los clientes nativos heredan el caso automáticamente al leer el fichero.

Los campos `_comment` y `why` son documentación y los lectores los ignoran.
```

- [ ] **Step 7: Verificar la suite completa de la fase 0**

Run: `flutter test`
Expected: PASS todo. Ninguno de los tests preexistentes debe haber cambiado.

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 8: Commit**

```bash
git add shared/rules/m3u-grammar.md shared/fixtures/ test/shared_rules_test.dart
git commit -m "docs: gramática M3U normativa y fixtures compartidas

Convierte las regresiones descubiertas con una lista real de 336 canales en
una fixture que los tres clientes ejecutan contra su propia implementación.
Es el mecanismo que evita la deriva entre Flutter, Apple TV y Tizen/webOS."
```

---

# Fase A — Android TV, Google TV y Fire TV

### Task 4: `DeviceClass` y su detección

**Files:**
- Create: `lib/core/platform/device_class.dart`
- Create: `lib/presentation/providers/platform_providers.dart`
- Modify: `android/app/src/main/kotlin/io/github/juanangarcia/freeiptvplayer/MainActivity.kt`
- Modify: `lib/main.dart:29-72`
- Test: `test/device_class_test.dart`

**Interfaces:**
- Produces:
  - `enum DeviceClass { tv, desktop, mobile }` con `bool get isTv`.
  - `enum HostPlatform { android, ios, desktop }`.
  - `DeviceClassDetector.detect() → Future<DeviceClass>`, `DeviceClassDetector.fallback() → DeviceClass` y la función pura `DeviceClassDetector.resolve({required bool isLeanback, required bool isFireTv, required bool isTelevisionUiMode, required bool hasTouchscreen, required HostPlatform platform}) → DeviceClass`.
  - `final deviceClassProvider = Provider<DeviceClass>(...)` en `lib/presentation/providers/platform_providers.dart`. **Todas las tasks siguientes leen el modo televisor de aquí**, nunca de `Platform` ni del ancho.

- [ ] **Step 1: Escribir el test que falla**

Crea `test/device_class_test.dart`. El caso decisivo es el último: la regla de «sin pantalla táctil» tiene que ser exclusiva de Android, o cualquier escritorio sin táctil se convertiría en televisor.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';

void main() {
  DeviceClass resolve({
    bool isLeanback = false,
    bool isFireTv = false,
    bool isTelevisionUiMode = false,
    bool hasTouchscreen = true,
    HostPlatform platform = HostPlatform.android,
  }) => DeviceClassDetector.resolve(
    isLeanback: isLeanback,
    isFireTv: isFireTv,
    isTelevisionUiMode: isTelevisionUiMode,
    hasTouchscreen: hasTouchscreen,
    platform: platform,
  );

  group('DeviceClassDetector.resolve', () {
    test('the leanback feature means television', () {
      expect(resolve(isLeanback: true), DeviceClass.tv);
    });

    test('the Fire TV feature means television', () {
      expect(resolve(isFireTv: true), DeviceClass.tv);
    });

    test('a television ui mode means television', () {
      expect(resolve(isTelevisionUiMode: true), DeviceClass.tv);
    });

    test('an Android device with no touchscreen is a television', () {
      // Some set-top boxes report neither feature; this is the last tell.
      expect(resolve(hasTouchscreen: false), DeviceClass.tv);
    });

    test('a plain Android device is mobile', () {
      expect(resolve(), DeviceClass.mobile);
    });

    test('iOS is mobile', () {
      expect(resolve(platform: HostPlatform.ios), DeviceClass.mobile);
    });

    test('desktop is desktop', () {
      expect(resolve(platform: HostPlatform.desktop), DeviceClass.desktop);
    });

    test('a desktop with no touchscreen is still a desktop', () {
      // The no-touchscreen rule is Android-only on purpose. Applied
      // everywhere it would turn every desktop into a television.
      expect(
        resolve(hasTouchscreen: false, platform: HostPlatform.desktop),
        DeviceClass.desktop,
      );
    });
  });

  test('isTv is only true for tv', () {
    expect(DeviceClass.tv.isTv, isTrue);
    expect(DeviceClass.mobile.isTv, isFalse);
    expect(DeviceClass.desktop.isTv, isFalse);
  });
}
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/device_class_test.dart`
Expected: FAIL — `Error: Couldn't resolve the package ... device_class.dart` porque el fichero no existe.

- [ ] **Step 3: Escribir `DeviceClass`**

Crea `lib/core/platform/device_class.dart`:

```dart
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which host platform the app is running on, as far as the decision below
/// cares. Passed in rather than read from [Platform] so that
/// [DeviceClassDetector.resolve] stays pure and every branch is testable.
enum HostPlatform { android, ios, desktop }

/// What kind of machine the app is running on.
///
/// Deliberately independent of screen width. A 1080p television reports
/// 960x540 dp at density 2.0 while a Fire TV Stick reports 1280x720 dp at
/// density 1.5, so the two land in different `LayoutMode` buckets despite
/// being the same living room. Width decides the layout; this decides the
/// input model.
enum DeviceClass {
  tv,
  desktop,
  mobile;

  bool get isTv => this == DeviceClass.tv;
}

abstract final class DeviceClassDetector {
  static const MethodChannel _channel = MethodChannel(
    'io.github.juanangarcia.freeiptvplayer/platform',
  );

  /// Asks the host what it is, degrading to what Dart alone can tell.
  ///
  /// Callers guard this: a failure must not cost the user the app for the
  /// sake of an input-model hint — worst case the D-pad affordances stay off.
  static Future<DeviceClass> detect() async {
    if (!kIsWeb && Platform.isAndroid) {
      final traits = await _channel.invokeMapMethod<String, bool>(
        'deviceTraits',
      );
      if (traits != null) {
        return resolve(
          isLeanback: traits['isLeanback'] ?? false,
          isFireTv: traits['isFireTv'] ?? false,
          isTelevisionUiMode: traits['isTelevisionUiMode'] ?? false,
          hasTouchscreen: traits['hasTouchscreen'] ?? true,
          platform: HostPlatform.android,
        );
      }
    }
    return fallback();
  }

  /// The decision itself. Pure, so the matrix of cases is unit-testable.
  static DeviceClass resolve({
    required bool isLeanback,
    required bool isFireTv,
    required bool isTelevisionUiMode,
    required bool hasTouchscreen,
    required HostPlatform platform,
  }) {
    if (isLeanback || isFireTv || isTelevisionUiMode) return DeviceClass.tv;

    // Some Android set-top boxes advertise neither feature. On Android the
    // absence of a touchscreen is the remaining tell. The rule is scoped to
    // Android on purpose: applied everywhere it would turn every desktop
    // without a touchscreen into a television.
    if (platform == HostPlatform.android && !hasTouchscreen) {
      return DeviceClass.tv;
    }

    return switch (platform) {
      HostPlatform.android || HostPlatform.ios => DeviceClass.mobile,
      HostPlatform.desktop => DeviceClass.desktop,
    };
  }

  /// What can be told without asking the host: used on every non-Android
  /// platform, and as the default before [detect] has run.
  static DeviceClass fallback() {
    if (kIsWeb) return DeviceClass.desktop;
    if (Platform.isAndroid || Platform.isIOS) return DeviceClass.mobile;
    return DeviceClass.desktop;
  }
}
```

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/device_class_test.dart`
Expected: PASS, 9 tests.

- [ ] **Step 5: Implementar el lado Kotlin**

Sustituye por completo `android/app/src/main/kotlin/io/github/juanangarcia/freeiptvplayer/MainActivity.kt`:

```kotlin
package io.github.juanangarcia.freeiptvplayer

import android.content.pm.PackageManager
import android.content.res.Configuration
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val CHANNEL = "io.github.juanangarcia.freeiptvplayer/platform"

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "deviceTraits" -> result.success(deviceTraits())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Reports raw platform traits and lets Dart decide what they mean.
     *
     * The decision deliberately does not live here: on the Dart side it is a
     * pure function with unit tests, and there is no test harness for this
     * class.
     */
    private fun deviceTraits(): Map<String, Boolean> {
        val uiMode =
            resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK
        return mapOf(
            "isLeanback" to
                packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK),
            "isFireTv" to
                packageManager.hasSystemFeature("amazon.hardware.fire_tv"),
            "isTelevisionUiMode" to
                (uiMode == Configuration.UI_MODE_TYPE_TELEVISION),
            "hasTouchscreen" to
                packageManager.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN),
        )
    }
}
```

- [ ] **Step 6: Escribir el provider**

Crea `lib/presentation/providers/platform_providers.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/device_class.dart';

/// What kind of machine this is.
///
/// Overridden in `main()` with the detected value, the same way
/// `bootstrappedSettingsProvider` is. The default keeps existing widget tests
/// working without an override; a test that exercises television behaviour
/// overrides it to [DeviceClass.tv].
final deviceClassProvider = Provider<DeviceClass>(
  (ref) => DeviceClassDetector.fallback(),
);
```

- [ ] **Step 7: Conectar en `main()`**

En `lib/main.dart`, tras el bloque de `FullscreenService.ensureInitialized` y antes de `SystemChrome.setSystemUIOverlayStyle`, añade la detección. Añade los imports de `core/platform/device_class.dart` y `presentation/providers/platform_providers.dart`.

```dart
  // Which input model the UI should present. Guarded: a failure here costs
  // the D-pad affordances, not the launch.
  var deviceClass = DeviceClassDetector.fallback();
  await _guard('clase de dispositivo', () async {
    deviceClass = await DeviceClassDetector.detect();
  });

  // A television is landscape-only. This is done here and not in the manifest
  // because the same APK also serves phones, which keep their rotation.
  if (deviceClass.isTv) {
    await _guard(
      'orientación',
      () => SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
  }
```

Y añade el override en el `ProviderScope`, junto a los dos que ya hay:

```dart
        deviceClassProvider.overrideWithValue(deviceClass),
```

- [ ] **Step 8: Verificar que nada se ha roto**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test`
Expected: PASS todo, incluidos los tests preexistentes de `app_shell_test.dart`, que siguen funcionando porque el provider tiene un valor por defecto.

- [ ] **Step 9: Commit**

```
git add lib/core/platform/device_class.dart \
        lib/presentation/providers/platform_providers.dart \
        android/app/src/main/kotlin/io/github/juanangarcia/freeiptvplayer/MainActivity.kt \
        lib/main.dart test/device_class_test.dart
```

Mensaje: `feat: detecta televisores como eje independiente del ancho` — cuerpo explicando que el ancho no sirve porque un panel 1080p a densidad 2.0 y un Fire TV Stick a 1.5 caen en `LayoutMode` distintos siendo el mismo salón, y que la decisión vive en Dart como función pura para poder testear la matriz de casos.

### Task 5: Las primitivas de foco

**Files:**
- Create: `lib/core/widgets/focusable.dart`
- Create: `lib/core/widgets/focus_ring.dart`
- Test: `test/focusable_test.dart`

**Interfaces:**
- Produces:
  - `class InteractionState { const InteractionState({required bool hovered, required bool focused}); bool get active; }`
  - `class Focusable extends StatefulWidget` con `Focusable({required VoidCallback onTap, required Widget Function(BuildContext, InteractionState) builder, bool autofocus = false, FocusNode? focusNode, bool enabled = true, MouseCursor mouseCursor = SystemMouseCursors.click, Key? key})`.
  - `class FocusRing extends StatelessWidget` con `FocusRing({required bool visible, required Widget child, Radius radius = AppRadius.card, bool strong = false, Key? key})`.
- Las tasks 6 a 10 consumen estas tres.

- [ ] **Step 1: Escribir el test que falla**

Crea `test/focusable_test.dart`. Prueba las tres cosas que un mando necesita: que el widget entra en el recorrido de foco, que Enter y Select lo activan, y que hover y foco producen el mismo estado `active`.

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/widgets/focusable.dart';

void main() {
  /// Two focusables side by side, each reporting its own active state.
  Future<List<bool>> pumpPair(WidgetTester tester, List<int> taps) async {
    final active = [false, false];
    await tester.pumpWidget(
      MaterialApp(
        home: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Row(
            children: [
              for (var i = 0; i < 2; i++)
                Focusable(
                  autofocus: i == 0,
                  onTap: () => taps.add(i),
                  builder: (context, state) {
                    active[i] = state.active;
                    return SizedBox(width: 100, height: 100, key: ValueKey(i));
                  },
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return active;
  }

  testWidgets('takes focus and reports it as active', (tester) async {
    final active = await pumpPair(tester, []);

    expect(active[0], isTrue, reason: 'the autofocused item is active');
    expect(active[1], isFalse);
  });

  testWidgets('a right arrow moves focus to the next item', (tester) async {
    final active = await pumpPair(tester, []);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(active[0], isFalse);
    expect(active[1], isTrue);
  });

  testWidgets('Enter activates the focused item', (tester) async {
    final taps = <int>[];
    await pumpPair(tester, taps);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(taps, [0]);
  });

  testWidgets('the D-pad centre activates the focused item', (tester) async {
    // Android TV and Fire TV remotes send `select`, not `enter`.
    final taps = <int>[];
    await pumpPair(tester, taps);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, [0]);
  });

  testWidgets('a tap works and moves focus onto what was tapped', (
    tester,
  ) async {
    final taps = <int>[];
    final active = await pumpPair(tester, taps);

    await tester.tap(find.byKey(const ValueKey(1)));
    await tester.pump();

    expect(taps, [1]);
    expect(active[1], isTrue, reason: 'focus follows the tap');
    expect(active[0], isFalse);
  });

  testWidgets('a disabled focusable does not fire', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Focusable(
          enabled: false,
          onTap: () => taps.add(0),
          builder: (context, state) =>
              const SizedBox(width: 100, height: 100, key: ValueKey(0)),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey(0)));
    await tester.pump();

    expect(taps, isEmpty);
  });
}
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/focusable_test.dart`
Expected: FAIL — no se resuelve `focusable.dart`.

- [ ] **Step 3: Escribir `Focusable`**

Crea `lib/core/widgets/focusable.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The interaction state a [Focusable] hands to its builder.
class InteractionState {
  const InteractionState({required this.hovered, required this.focused});

  final bool hovered;
  final bool focused;

  /// Whether the child should render its raised / highlighted treatment.
  ///
  /// Hover and focus collapse into one flag on purpose: the design has a
  /// single "lifted" look, and a remote control produces focus exactly where
  /// a mouse produces hover.
  bool get active => hovered || focused;
}

/// Makes anything tappable also reachable and activatable with a D-pad.
///
/// Built on [FocusableActionDetector], the only primitive that reports hover
/// and focus and binds activation keys in one place. A bare [GestureDetector]
/// takes no part in focus traversal at all, which is why a remote could not
/// reach a single card before this existed.
class Focusable extends StatefulWidget {
  const Focusable({
    required this.onTap,
    required this.builder,
    this.autofocus = false,
    this.focusNode,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    super.key,
  });

  final VoidCallback onTap;

  /// Renders the child from the current interaction state.
  final Widget Function(BuildContext context, InteractionState state) builder;

  final bool autofocus;
  final FocusNode? focusNode;
  final bool enabled;
  final MouseCursor mouseCursor;

  @override
  State<Focusable> createState() => _FocusableState();
}

class _FocusableState extends State<Focusable> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _internalNode;

  /// The node is owned here rather than left to [FocusableActionDetector] so
  /// that a pointer tap can move focus onto what was tapped. Without it the
  /// next D-pad press continues from wherever focus was left, which reads as
  /// the highlight jumping somewhere the user is not looking.
  FocusNode get _node =>
      widget.focusNode ??
      (_internalNode ??= FocusNode(debugLabel: 'Focusable'));

  @override
  void dispose() {
    _internalNode?.dispose();
    super.dispose();
  }

  void _activate() {
    if (!widget.enabled) return;
    _node.requestFocus();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final state = InteractionState(hovered: _hovered, focused: _focused);

    return FocusableActionDetector(
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      focusNode: _node,
      mouseCursor: widget.mouseCursor,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // NOT `onShowFocusHighlight`: it is gated on Flutter's
      // `FocusHighlightMode`, which starts as `touch` on the Android family
      // (Android TV and Fire TV included) and only flips to `traditional`
      // once a keyboard-shaped event is seen — see
      // FocusableActionDetector's `_canShowHighlight` in
      // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
      // for an autofocused item until some later key press. `onFocusChange`
      // reports raw focus state, which is what a remote-first UI needs.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      // `select` is what an Android TV or Fire TV remote sends for the D-pad
      // centre; the rest cover keyboards.
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? _activate : null,
        child: widget.builder(context, state),
      ),
    );
  }
}
```

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/focusable_test.dart`
Expected: PASS, 6 tests.

- [ ] **Step 5: Escribir `FocusRing`**

Crea `lib/core/widgets/focus_ring.dart`:

```dart
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// A visible focus outline for widgets with no lifted state of their own —
/// rail items, icon buttons, table rows.
///
/// [strong] is set on televisions. At three metres a one-pixel translucent
/// border is simply invisible, so the ring gains a solid amber edge and a
/// halo; on a desktop that same treatment would be shouting.
class FocusRing extends StatelessWidget {
  const FocusRing({
    required this.visible,
    required this.child,
    this.radius = AppRadius.card,
    this.strong = false,
    super.key,
  });

  final bool visible;
  final Widget child;
  final Radius radius;

  /// Television emphasis: thicker, opaque, with a halo.
  final bool strong;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.fast,
    curve: AppMotion.spatial,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(radius),
      border: Border.all(
        color: visible
            ? (strong ? AppColors.amberLight : AppColors.borderStrong)
            : Colors.transparent,
        width: strong ? 2.5 : 1.5,
      ),
      boxShadow: visible && strong
          // Derived from the token, not a literal: 0x66 is 0.4 of 255, so the
          // halo follows the brand amber if it is ever retuned. Not const,
          // because withValues is not a const expression.
          ? [
              BoxShadow(
                color: AppColors.amberLight.withValues(alpha: 0.4),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ]
          : null,
    ),
    child: child,
  );
}
```

- [ ] **Step 6: Verificar**

Run: `flutter analyze && flutter test test/focusable_test.dart`
Expected: sin issues, tests en verde.

- [ ] **Step 7: Commit**

```
git add lib/core/widgets/focusable.dart lib/core/widgets/focus_ring.dart \
        test/focusable_test.dart
```

Mensaje: `feat: primitivas de foco para navegación con mando` — cuerpo explicando que `Focusable` colapsa hover y foco en un único estado `active`, que es lo que el diseño ya trataba como un solo aspecto, y que incluye `LogicalKeyboardKey.select` porque es lo que envía el centro del D-pad.

### Task 6: Las animaciones de tarjeta reaccionan al foco

**Files:**
- Modify: `lib/core/widgets/hover_scale.dart` (los tres widgets)
- Test: `test/focusable_test.dart`

**Interfaces:**
- Consumes: `Focusable`, `InteractionState` de la Task 5.
- Produces: `HoverScale`, `HoverLift` y `SpatialCard` sin cambios de API pública, pero reaccionando también al foco. Siguen aceptando `child` y `enabled`; ninguna llamada existente necesita cambios.

- [ ] **Step 1: Escribir el test que falla**

Añade a `test/focusable_test.dart` el import que falta y el test, dentro de `main()`:

```dart
import 'package:free_iptv_player/core/widgets/hover_scale.dart';
```

```dart
  testWidgets('HoverScale grows when it receives focus', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Focus(
          autofocus: true,
          child: HoverScale(child: SizedBox(width: 100, height: 100)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scale.scale, greaterThan(1.0), reason: 'focus lifts the card');
  });
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/focusable_test.dart --plain-name 'HoverScale grows'`
Expected: FAIL — `Expected: a value greater than <1.0>  Actual: <1.0>`. El widget solo mira el hover.

- [ ] **Step 3: Hacer los tres widgets sensibles al foco**

En `lib/core/widgets/hover_scale.dart`, en cada uno de los tres `State`, sustituye el `MouseRegion` por un `FocusableActionDetector` que alimente un único flag. El patrón, aplicado a `_HoverScaleState`:

> **CORRECCIÓN (descubierta ejecutando la task 6).** El bloque de código de abajo usa
> `FocusableActionDetector` para un papel de *solo observar*, y eso es un defecto.
> `FocusableActionDetector` construye internamente un `Focus` con
> `canRequestFocus: _canRequestFocus`, que **no es configurable por el llamante**: vale
> `widget.enabled` en modo tradicional y `true` incondicionalmente en modo direccional —el de
> una app de TV— (`packages/flutter/lib/src/widgets/actions.dart:1342-1344` y `:1366`). Es
> decir, **siempre es una parada de foco**. Un contenedor que solo quiere iluminarse cuando el
> foco está dentro se convertiría en una segunda parada, y el mando necesitaría dos
> pulsaciones para pasar un elemento.
>
> El primitivo correcto para observar sin ser parada es:
>
> ```dart
> Focus(
>   canRequestFocus: false,
>   skipTraversal: true,
>   // Se invoca con focusNode.hasFocus, que es cierto también cuando el foco
>   // está en un descendiente (focus_scope.dart:686).
>   onFocusChange: (value) { ... },
>   child: MouseRegion(... hover como antes ...),
> )
> ```
>
> Conservar `MouseRegion` para el hover es además más robusto: esquiva por completo el gating
> de `FocusHighlightMode` que afecta también a `onShowHoverHighlight`.


```dart
class _HoverScaleState extends State<HoverScale> {
  bool _hovered = false;
  bool _focused = false;

  /// Hover and focus produce the same lift: a remote control has no pointer,
  /// so focus is the only way the card can signal it is the one that will
  /// respond.
  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return FocusableActionDetector(
      descendantsAreFocusable: true,
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // NOT `onShowFocusHighlight`: it is gated on Flutter's
      // `FocusHighlightMode`, which starts as `touch` on the Android family
      // (Android TV and Fire TV included) and only flips to `traditional`
      // once a keyboard-shaped event is seen — see
      // FocusableActionDetector's `_canShowHighlight` in
      // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
      // for an autofocused item until some later key press. `onFocusChange`
      // reports raw focus state, which is what a remote-first UI needs.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: AnimatedScale(
        scale: _active ? widget.scale : 1.0,
        duration: widget.duration,
        curve: AppMotion.spatial,
        child: widget.child,
      ),
    );
  }
}
```

Aplica el mismo cambio a `_HoverLiftState`, donde `_hovered` alimenta el `AnimatedSlide`, y a `_SpatialCardState`, donde la línea `final active = widget.enabled && _hovered;` pasa a `final active = widget.enabled && _active;`.

Actualiza además el docstring de `SpatialCard`, que hoy afirma que en táctil no hay interacción disponible:

```dart
/// On touch platforms neither hover nor focus is available, so the cards
/// simply render in their resting perspective. On a television the D-pad
/// provides focus, and the cards straighten as the highlight reaches them.
```

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/focusable_test.dart`
Expected: PASS, 7 tests.

- [ ] **Step 5: Verificar que no hay regresión en escritorio**

Run: `flutter test`
Expected: PASS todo. `app_shell_test.dart` y `preferences_panel_test.dart` recorren el árbol real y detectarían un `FocusableActionDetector` mal anidado.

- [ ] **Step 6: Commit**

```
git add lib/core/widgets/hover_scale.dart test/focusable_test.dart
```

Mensaje: `feat: las tarjetas se elevan también con el foco` — cuerpo señalando que la API pública no cambia, así que ninguna llamada existente se toca.

### Task 7: Las tarjetas de medios, alcanzables con mando

**Files:**
- Modify: `lib/presentation/widgets/media_cards.dart` (`_PosterCardState`, `_LeadCardState`, `ResumeCard`, `_RemoveButton`)
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Consumes: `Focusable`, `InteractionState`, `FocusRing` de la Task 5.
- Produces: `PosterCard`, `LeadCard` y `ResumeCard` con la misma API pública. `ResumeCard` mantiene `onTap` y `onRemove`, y ambos son ahora alcanzables por separado.

- [ ] **Step 1: Escribir el test que falla**

Crea `test/tv_navigation_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/presentation/widgets/media_cards.dart';

void main() {
  testWidgets('a poster card is reachable and activatable with a D-pad', (
    tester,
  ) async {
    final taps = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Row(
              children: [
                for (final title in ['Uno', 'Dos'])
                  PosterCard(
                    title: title,
                    meta: '2024',
                    artworkUrl: null,
                    onTap: () => taps.add(title),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Reach the first card, then the second, then activate it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, ['Dos']);
  });
}
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart`
Expected: FAIL — `Expected: ['Dos']  Actual: []`. Las tarjetas no son enfocables, así que el D-pad no llega y `select` no activa nada.

- [ ] **Step 3: Convertir `_PosterCardState`**

Sustituye el `MouseRegion` + `GestureDetector` externos por un `Focusable`, y usa el `state.active` que entrega en lugar de `_hovered`. El campo `_hovered` desaparece.

```dart
class _PosterCardState extends State<PosterCard> {
  @override
  Widget build(BuildContext context) {
    // The design's posters are 186 x 262 — a 1:1.41 ratio.
    final posterHeight = widget.width * PosterCard.posterRatio;
    final glow = AppColors.tintFor(widget.title);

    return SizedBox(
      width: widget.width,
      child: Focusable(
        onTap: widget.onTap,
        builder: (context, state) {
          final active = state.active;
          return AnimatedSlide(
            offset: Offset(0, active ? -0.05 : 0),
            duration: AppMotion.slow,
            curve: AppMotion.spatial,
            child: AnimatedScale(
              scale: active ? 1.045 : 1.0,
              duration: AppMotion.slow,
              curve: AppMotion.spatial,
              child: Column(
                // ... unchanged, with every `_hovered` replaced by `active`
              ),
            ),
          );
        },
      ),
    );
  }
}
```

Dentro del `Column` hay cuatro apariciones de `_hovered` que pasan a `active`: el `border.color`, el `boxShadow`, y el `AnimatedOpacity` del chip de reproducción.

El `AmberPlayChip` anidado tiene que dejar de ser una parada de foco propia, o el recorrido se detendría dos veces sobre la misma acción. Envuélvelo:

```dart
                              child: ExcludeFocus(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AmberPlayChip(
                                    onPressed: widget.onTap,
                                    size: 30,
                                  ),
                                ),
                              ),
```

- [ ] **Step 4: Convertir `_LeadCardState`**

Aquí hay **dos** acciones distintas (`onPlay` y `onDetails`), así que la tarjeta **no** se envuelve entera en un `Focusable`: eso haría inalcanzable uno de los dos botones. Sustituye solo el `MouseRegion` por un `FocusableActionDetector` con `descendantsAreFocusable: true`, que ilumina la tarjeta cuando el foco está en cualquiera de sus botones, y deja `AmberButton` y `GhostButton` como las paradas de foco reales.

> **CORRECCIÓN (descubierta ejecutando la task 6).** El bloque de código de abajo usa
> `FocusableActionDetector` para un papel de *solo observar*, y eso es un defecto.
> `FocusableActionDetector` construye internamente un `Focus` con
> `canRequestFocus: _canRequestFocus`, que **no es configurable por el llamante**: vale
> `widget.enabled` en modo tradicional y `true` incondicionalmente en modo direccional —el de
> una app de TV— (`packages/flutter/lib/src/widgets/actions.dart:1342-1344` y `:1366`). Es
> decir, **siempre es una parada de foco**. Un contenedor que solo quiere iluminarse cuando el
> foco está dentro se convertiría en una segunda parada, y el mando necesitaría dos
> pulsaciones para pasar un elemento.
>
> El primitivo correcto para observar sin ser parada es:
>
> ```dart
> Focus(
>   canRequestFocus: false,
>   skipTraversal: true,
>   // Se invoca con focusNode.hasFocus, que es cierto también cuando el foco
>   // está en un descendiente (focus_scope.dart:686).
>   onFocusChange: (value) { ... },
>   child: MouseRegion(... hover como antes ...),
> )
> ```
>
> Conservar `MouseRegion` para el hover es además más robusto: esquiva por completo el gating
> de `FocusHighlightMode` que afecta también a `onShowHoverHighlight`.


```dart
class _LeadCardState extends State<LeadCard> {
  bool _hovered = false;
  bool _focused = false;

  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    final glow = AppColors.tintFor(widget.title);

    return SizedBox(
      width: widget.width,
      child: FocusableActionDetector(
        // The card has two actions: the buttons stay the focus stops and the
        // card only reflects that focus is somewhere inside it.
        descendantsAreFocusable: true,
        onShowHoverHighlight: (value) {
          if (value != _hovered) setState(() => _hovered = value);
        },
        // NOT `onShowFocusHighlight`: it is gated on Flutter's
        // `FocusHighlightMode`, which starts as `touch` on the Android family
        // (Android TV and Fire TV included) and only flips to `traditional`
        // once a keyboard-shaped event is seen — see
        // FocusableActionDetector's `_canShowHighlight` in
        // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
        // until some later key press. `onFocusChange` reports raw focus
        // state, which is what a remote-first UI needs.
        onFocusChange: (value) {
          if (value != _focused) setState(() => _focused = value);
        },
        child: AnimatedSlide(
          offset: Offset(0, _active ? -0.03 : 0),
          // ... unchanged, with `_hovered` replaced by `_active`
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Convertir `ResumeCard`**

Tiene también dos acciones. Sustituye el `GestureDetector` externo por un `Focusable` para `onTap` — `SpatialCard` ya reacciona al foco por sí mismo desde la Task 6:

```dart
    // El envoltorio que observa va POR FUERA de la parada de foco, no por
    // dentro. `hasFocus` es `hasPrimaryFocus || primaryFocus.ancestors
    // .contains(this)` (focus_manager.dart:766-767), así que un nodo solo ve
    // el foco de sus DESCENDIENTES. Con `Focusable` por fuera, el nodo
    // observador de `SpatialCard` quedaría por debajo del que tiene el foco y
    // la tarjeta nunca se enderezaría con el mando.
    return spatial
        ? SpatialCard(
            child: Focusable(
              onTap: onTap,
              builder: (context, state) => card,
            ),
          )
        : Focusable(
            onTap: onTap,
            builder: (context, state) => card,
          );
```

Y en `_RemoveButton`, sustituye el `GestureDetector` por un `Focusable` con anillo propio:

```dart
  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Quitar de Continuar viendo',
    child: Semantics(
      button: true,
      label: 'Quitar de Continuar viendo',
      child: Focusable(
        onTap: onTap,
        builder: (context, state) => FocusRing(
          visible: state.focused,
          radius: AppRadius.pill,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.canvas.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.close_rounded,
              size: 14,
              color: Colors.white.withValues(alpha: state.active ? 1 : 0.7),
            ),
          ),
        ),
      ),
    ),
  );
```

Añade los imports de `../../core/widgets/focusable.dart` y `../../core/widgets/focus_ring.dart` al principio de `media_cards.dart`.

- [ ] **Step 6: Ejecutar los tests y verificar que pasan**

Run: `flutter test test/tv_navigation_test.dart`
Expected: PASS.

Run: `flutter test`
Expected: PASS todo.

- [ ] **Step 7: Commit**

```
git add lib/presentation/widgets/media_cards.dart test/tv_navigation_test.dart
```

Mensaje: `feat: las tarjetas de medios son alcanzables con mando` — cuerpo explicando que `LeadCard` no se envuelve entera porque tiene dos acciones y hacerlo dejaría uno de los dos botones inalcanzable.

### Task 8: El rail, navegable con mando y forzado en televisor

**Files:**
- Modify: `lib/presentation/shell/app_rail.dart` (`AppRail`, `_RailItemState`, `_RailIconState`)
- Modify: `lib/presentation/shell/app_shell.dart:52-70`
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Consumes: `Focusable`, `FocusRing` de la Task 5; `deviceClassProvider` de la Task 4.
- Produces: `AppRail` gana el parámetro `bool tv = false`. `AppShell` usa el layout de rail cuando `mode.usesRail || deviceClass.isTv`.

- [ ] **Step 1: Escribir el test que falla**

Añade al principio de `test/tv_navigation_test.dart` los imports y la lista de prueba, y luego el test:

```dart
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';
import 'package:free_iptv_player/presentation/providers/platform_providers.dart';
import 'package:free_iptv_player/presentation/providers/repository_providers.dart';
import 'package:free_iptv_player/presentation/shell/app_destination.dart';
import 'package:free_iptv_player/presentation/shell/app_shell.dart';
import 'package:free_iptv_player/presentation/shell/navigation_provider.dart';

const _playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="laliga.es" group-title="Deportes · Fútbol",Movistar LaLiga 4K
http://stream.example.com/laliga.m3u8
#EXTINF:-1 tvg-id="24h.es" group-title="Noticias · Nacional",RTVE 24H
http://stream.example.com/24h.m3u8
''';
```

Añade este helper dentro de `main()`, que las tasks 8, 10 y 13 reutilizan:

```dart
  /// Boots the real shell as a television against an in-memory database.
  Future<ProviderContainer> pumpTv(
    WidgetTester tester, {
    Size size = const Size(1280, 720),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        deviceClassProvider.overrideWithValue(DeviceClass.tv),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('es', 'ES'),
          home: const AppShell(),
        ),
      ),
    );
    await container.read(playlistRepositoryProvider).addPlaylist(
      const PlaylistDraft.text(name: 'Prueba', content: _playlist),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return container;
  }

  testWidgets('a television uses the rail even at a compact width', (
    tester,
  ) async {
    // 640x480 would fall to `compact` and get the phone tab bar, which is
    // unreachable with a remote.
    await pumpTv(tester, size: const Size(640, 480));

    // The rail exposes each destination by tooltip; the tab bar uses labels.
    expect(find.byTooltip('Canales'), findsOneWidget);
    expect(find.text('Mi lista'), findsNothing);
  });
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart --plain-name 'a television uses the rail'`
Expected: FAIL — `Expected: exactly one matching node  Actual: no matching nodes`, porque a 640 dp el shell elige el tab bar.

- [ ] **Step 3: Forzar el rail en televisor**

En `lib/presentation/shell/app_shell.dart`, dentro de `AppShell.build`:

```dart
    final mode = Breakpoints.of(context);
    final deviceClass = ref.watch(deviceClassProvider);
    // A television always gets the rail. Its reported width is unreliable —
    // density varies between panels and sticks — and the floating bottom tab
    // bar is unreachable in a ten-foot layout anyway.
    final usesRail = mode.usesRail || deviceClass.isTv;
```

y sustituye la condición del `Stack`, que hoy dice `else if (mode.usesRail)`:

```dart
            else if (usesRail)
```

Añade el import de `../providers/platform_providers.dart`.

- [ ] **Step 4: Hacer enfocables los items del rail**

En `lib/presentation/shell/app_rail.dart`, añade el parámetro de televisor y el grupo de recorrido:

```dart
class AppRail extends StatelessWidget {
  const AppRail({
    required this.current,
    required this.onSelect,
    required this.onSearch,
    this.tv = false,
    super.key,
  });

  final AppDestination current;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onSearch;

  /// Television emphasis for the focus ring.
  final bool tv;
```

Envuelve la `Column` del rail para que arriba/abajo se quede dentro del rail:

```dart
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Column(
```

Pasa `tv: tv` a cada `_RailItem` y al `_RailIcon`, y añade el campo `final bool tv;` a ambos widgets internos con su parámetro `required this.tv` en el constructor.

`_RailItemState.build` pasa a:

```dart
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Tooltip(
        message: widget.destination.label,
        preferBelow: false,
        child: Semantics(
          button: true,
          selected: selected,
          label: widget.destination.label,
          child: Focusable(
            onTap: widget.onTap,
            builder: (context, state) => SizedBox(
              width: 60,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  FocusRing(
                    visible: state.focused,
                    radius: AppRadius.navItem,
                    strong: widget.tv,
                    child: AnimatedContainer(
                      duration: AppMotion.normal,
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.glassSelected
                            : (state.active
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.transparent),
                        borderRadius: const BorderRadius.all(AppRadius.navItem),
                        border: Border.all(
                          color: selected
                              ? AppColors.borderStrong
                              : Colors.transparent,
                        ),
                      ),
                      child: Icon(
                        selected
                            ? widget.destination.selectedIcon
                            : widget.destination.icon,
                        size: 21,
                        color: selected
                            ? AppColors.foregroundStrong
                            : Colors.white.withValues(
                                alpha: state.active ? 0.7 : 0.42,
                              ),
                      ),
                    ),
                  ),
                  // The glowing cyan presence dot on the right edge.
                  // ... unchanged
                ],
              ),
            ),
          ),
        ),
      ),
    );
```

El campo `_hovered` de `_RailItemState` desaparece, y con él la clase puede seguir siendo `StatefulWidget` o pasar a `StatelessWidget`; déjala como está para minimizar el diff.

Aplica el mismo tratamiento a `_RailIconState`: `Focusable` en lugar de `MouseRegion` + `GestureDetector`, un `FocusRing(visible: state.focused, radius: AppRadius.navItem, strong: widget.tv)` alrededor del `SizedBox`, y `state.active` en el alfa del icono.

Añade los imports de `../../core/widgets/focusable.dart` y `../../core/widgets/focus_ring.dart`.

- [ ] **Step 5: Pasar el flag desde el shell**

En `app_shell.dart`, `_RailLayout` ya es un `ConsumerWidget`:

```dart
      AppRail(
        current: destination,
        tv: ref.watch(deviceClassProvider).isTv,
        onSelect: (target) =>
            ref.read(navigationProvider.notifier).go(target),
        onSearch: () => showSearchSheet(context),
      ),
```

- [ ] **Step 6: Ejecutar los tests y verificar que pasan**

Run: `flutter test test/tv_navigation_test.dart test/app_shell_test.dart`
Expected: PASS ambos. `app_shell_test.dart` sigue en verde porque no sobreescribe `deviceClassProvider` y el valor por defecto en el harness de test no es `tv`.

- [ ] **Step 7: Commit**

```
git add lib/presentation/shell/app_rail.dart lib/presentation/shell/app_shell.dart \
        test/tv_navigation_test.dart
```

Mensaje: `feat: rail navegable con mando y forzado en televisor` — cuerpo explicando que el ancho reportado por un televisor no es de fiar y que la barra inferior flotante es inalcanzable en un layout de salón.

### Task 9: Los carruseles no pierden el foco

**Files:**
- Modify: `lib/presentation/widgets/carousel_row.dart`
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Consumes: nada nuevo.
- Produces: `CarouselRow` gana el parámetro `bool tvMode = false`. Todas las llamadas existentes siguen compilando; los consumidores lo pasan leyendo `deviceClassProvider`.

- [ ] **Step 1: Escribir el test que falla**

El problema: el foco no puede llegar a una tarjeta que el `ListView` perezoso no ha construido. Añade a `test/tv_navigation_test.dart`:

```dart
  testWidgets('focus reaches cards beyond the visible viewport', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(600, 400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final taps = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CarouselRow(
            tvMode: true,
            height: 300,
            itemCount: 20,
            itemBuilder: (context, index) => PosterCard(
              title: 'Item $index',
              meta: '2024',
              artworkUrl: null,
              width: 120,
              onTap: () => taps.add(index),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Ten presses walk well past the ~5 cards that fit in 600 px. Without the
    // enlarged cache extent, focus dies at the edge of the built range.
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, isNotEmpty);
    expect(taps.single, greaterThan(4), reason: 'focus walked past the fold');
  });
```

Añade el import `import 'package:free_iptv_player/presentation/widgets/carousel_row.dart';`.

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart --plain-name 'focus reaches cards beyond'`
Expected: primero un error de compilación por el parámetro `tvMode`, que aún no existe. Añádelo como `this.tvMode = false` sin usarlo y vuelve a ejecutar: entonces falla en `greaterThan(4)`, que es el fallo real a arreglar.

- [ ] **Step 3: Implementar el modo televisor**

En `lib/presentation/widgets/carousel_row.dart`:

```dart
  const CarouselRow({
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.gap = 20,
    this.tvMode = false,
    super.key,
  });
```

```dart
  /// Keeps offscreen cards alive so a D-pad can reach them.
  final bool tvMode;
```

y en `build`, sustituyendo el `ListView.separated` actual:

```dart
    return SizedBox(
      height: height,
      child: ScrollConfiguration(
        behavior: const _DragScrollBehavior(),
        child: FocusTraversalGroup(
          // NOTE: this group does NOT confine D-pad movement. `inDirection`
          // takes its candidates from `currentNode.nearestScope!
          // .traversalDescendants` (focus_traversal.dart:1323) — the nearest
          // FocusScope, not the nearest FocusTraversalGroup. Directional
          // traversal is purely geometric across the scope, and geometry
          // already does the right thing: right lands on the next card in the
          // row, down on the row below. The group earns its place for
          // `next`/`previous` (Tab) ordering, which IS group-aware.

          policy: ReadingOrderTraversalPolicy(),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: padding,
            clipBehavior: Clip.none,
            // Focus cannot reach a child a lazy list has never built. Extra
            // screens of cards are kept alive on television so a D-pad press
            // always has somewhere to land.
            //
            // If this becomes the bottleneck with very long rows, the fix is
            // for this widget to track its own focused index and drive the
            // ScrollController — see the plan's risk note.
            cacheExtent: tvMode ? 3000 : null,
            itemCount: itemCount,
            separatorBuilder: (context, _) => SizedBox(width: gap),
            itemBuilder: itemBuilder,
          ),
        ),
      ),
    );
```

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/tv_navigation_test.dart`
Expected: PASS.

Si sigue muriendo en el borde, sube `cacheExtent` a `6000` y vuelve a probar. Si con `6000` tampoco pasa, **para y aplica el plan B** del spec: índice enfocado propio en `CarouselRow` y `ScrollController` animado. No sigas subiendo el número.

- [ ] **Step 5: Pasar `tvMode` desde los consumidores**

Run: `grep -rn "CarouselRow(" lib --include='*.dart'`

En cada uso, añade `tvMode: ref.watch(deviceClassProvider).isTv`. Si el widget contenedor no es un `ConsumerWidget`, conviértelo — es el patrón del resto de la capa de presentación.

- [ ] **Step 6: Verificar**

Run: `flutter analyze && flutter test`
Expected: sin issues, todo en verde.

- [ ] **Step 7: Commit**

```
git add lib/presentation/widgets/carousel_row.dart lib/presentation/screens/ \
        test/tv_navigation_test.dart
```

Mensaje: `feat: el foco alcanza las tarjetas fuera del viewport` — cuerpo explicando que un `ListView` perezoso no construye lo que no se ve y el foco no puede llegar a un hijo que no existe.

### Task 10: El resto de la superficie interactiva

**Files:**
- Modify: `lib/core/widgets/app_buttons.dart`
- Modify: `lib/core/widgets/progress_bar.dart`
- Modify: `lib/presentation/screens/channels/widgets/channel_row.dart`
- Modify: `lib/presentation/screens/detail/detail_screen.dart`
- Modify: `lib/presentation/screens/home/widgets/hero_carousel.dart`
- Modify: `lib/presentation/screens/home/widgets/live_sports_row.dart`
- Modify: `lib/presentation/screens/player/widgets/player_controls.dart`
- Modify: `lib/presentation/screens/player/widgets/cast_sheet.dart`
- Modify: `lib/presentation/screens/player/widgets/track_menu.dart`
- Modify: `lib/presentation/screens/search/search_sheet.dart`
- Modify: `lib/presentation/screens/settings/settings_screen.dart`
- Modify: `lib/presentation/screens/settings/widgets/add_playlist_dialog.dart`
- Modify: `lib/presentation/screens/settings/widgets/preferences_panel.dart`
- Modify: `lib/presentation/shell/app_tab_bar.dart`
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Consumes: `Focusable`, `InteractionState`, `FocusRing` de la Task 5.
- Produces: ninguna API nueva. Al terminar, `grep -rn "GestureDetector(" lib --include='*.dart'` solo debe encontrar los usos legítimos de gesto puro.

- [ ] **Step 1: Escribir el test que falla**

Un test de barrido que recorre el shell con Tab y cuenta paradas de foco distintas. Es lo que detecta un widget olvidado. Añade a `test/tv_navigation_test.dart`:

```dart
  testWidgets('every section of the shell has reachable focus stops', (
    tester,
  ) async {
    await pumpTv(tester);

    final visited = <int>{};
    for (var i = 0; i < 30; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final node = FocusManager.instance.primaryFocus;
      if (node != null) visited.add(identityHashCode(node));
    }

    // The rail alone has six stops. Anything under ten means whole regions of
    // the UI cannot be reached with a remote.
    expect(visited.length, greaterThanOrEqualTo(10));
  });
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart --plain-name 'every section of the shell'`
Expected: FAIL con un número por debajo de 10. **Apunta el número**: es la línea base contra la que medir el progreso de esta task.

- [ ] **Step 3: Convertir los botones y controles compartidos**

En `lib/core/widgets/app_buttons.dart`, cada botón (`AmberButton`, `GhostButton`, `AmberPlayChip` y los demás que encuentres allí) sigue el mismo patrón: sustituye su `MouseRegion` / `GestureDetector` por un `Focusable`, alimenta con `state.active` lo que antes alimentaba `_hovered`, y envuelve el cuerpo en `FocusRing(visible: state.focused, radius: AppRadius.button)`.

**Comprueba antes cada widget**: uno que ya sea `InkWell` es enfocable de serie, y ahí basta con añadir el `FocusRing` — envolverlo además en `Focusable` crearía dos paradas de foco sobre la misma acción.

- [ ] **Step 4: Convertir las filas, listas y diálogos**

Aplica el mismo tratamiento a cada elemento accionable de los once ficheros restantes de la lista. Las reglas, para no equivocarse:

- **Un elemento con una sola acción** → `Focusable` envolviéndolo entero.
- **Regla de anidamiento, y es fácil equivocarse:** si el elemento va dentro de un
  `HoverScale`, `HoverLift` o `SpatialCard`, el envoltorio de animación tiene que quedar
  **por fuera** del `Focusable`, nunca por dentro. Esos tres widgets solo observan, y
  `hasFocus` es `hasPrimaryFocus || primaryFocus.ancestors.contains(this)`
  (`focus_manager.dart:766-767`): un nodo solo ve el foco de sus descendientes. Puesto por
  dentro, la animación no reaccionaría nunca al mando. Afecta a `app_buttons.dart:32` y
  `:227`, que es donde viven `HoverLift` y `HoverScale` hoy: la forma correcta es
  `HoverLift(child: Focusable(...))`, no `Focusable(builder: ... HoverLift ...)`.
- **Un elemento con varias acciones** → deja los sub-controles como paradas de foco y usa `Focus(canRequestFocus: false, skipTraversal: true, onFocusChange: ...)` en el contenedor solo para el resaltado, igual que en `LeadCard` en la Task 7. **No uses `FocusableActionDetector` para esto**: siempre es una parada de foco (su `canRequestFocus` no es configurable), así que el contenedor se convertiría en una segunda parada y el mando necesitaría dos pulsaciones para pasar el elemento.
- **Diálogos y hojas modales** (`add_playlist_dialog`, `search_sheet`, `track_menu`, `cast_sheet`) → pon `autofocus: true` en el primer control, y para que el foco no escape al fondo envuelve el contenido en **`FocusScope`**, no en `FocusTraversalGroup`. **Un `FocusTraversalGroup` NO confina el movimiento con flechas**: `inDirection` saca sus candidatos de `currentNode.nearestScope!.traversalDescendants` (`focus_traversal.dart:1323`), es decir del `FocusScope` más cercano. Comprueba primero si el overlay ya se muestra como ruta (`showDialog`, `showModalBottomSheet`): `ModalRoute` instala su propio `FocusScope`, así que en ese caso no hace falta añadir nada y basta con el `autofocus`. Solo los overlays que se pintan en línea en el árbol necesitan el `FocusScope` explícito.
- **`TextField`** ya es enfocable; no lo envuelvas, añade solo el `FocusRing` si lo necesita visualmente.
- **`player_controls.dart`** → cada botón de la barra de control (play, pistas, casting, pantalla completa) tiene que ser una parada de foco, o en televisor el D-pad no puede abrir el menú de pistas. Pon `autofocus: true` en el botón de play, para que al despertar los controles el foco caiga donde el usuario espera.
- **`progress_bar.dart`** → si su arrastre de scrub es gesto puro, **déjalo**. Añade en su lugar una parada de foco que responda a izquierda/derecha, o déjalo fuera del recorrido: en televisor el rebobinado ya está en el D-pad desde la Task 12.
- **Nunca** convertir los arrastres de `player_gestures.dart`: son gesto puro y en televisor están desactivados de todos modos.

Ejecuta el test de barrido tras cada fichero para ver subir el número.

- [ ] **Step 5: Verificar que no queda ningún `GestureDetector` accionable**

Run: `grep -rn "GestureDetector(" lib --include='*.dart'`
Expected: solo apariciones en `lib/presentation/screens/player/widgets/player_gestures.dart` y, si conserva su arrastre, `lib/core/widgets/progress_bar.dart`. Cualquier otra es un elemento que el mando no puede alcanzar.

- [ ] **Step 6: Ejecutar toda la suite**

Run: `flutter test`
Expected: PASS todo, con el test de barrido en 10 o más.

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```
git add lib/core/widgets/ lib/presentation/ test/tv_navigation_test.dart
```

Mensaje: `feat: toda la superficie interactiva es alcanzable con mando` — cuerpo señalando que los únicos `GestureDetector` que quedan son los arrastres de `player_gestures`, y que los overlays pintados en línea pasan a llevar `FocusScope` —no `FocusTraversalGroup`, que no confina las flechas— para que el foco no se escape al fondo.

### Task 11: Overscan

**Files:**
- Create: `lib/core/widgets/tv_safe_area.dart`
- Modify: `lib/presentation/shell/app_shell.dart`
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Produces: `class TvSafeArea extends StatelessWidget` con `TvSafeArea({required bool enabled, required Widget child, Key? key})` y `static const EdgeInsets insets`.

- [ ] **Step 1: Escribir el test que falla**

Añade a `test/tv_navigation_test.dart`:

```dart
  testWidgets('a television inserts overscan margins', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TvSafeArea(enabled: true, child: SizedBox.expand()),
      ),
    );

    final padding = tester.widget<Padding>(
      find.descendant(
        of: find.byType(TvSafeArea),
        matching: find.byType(Padding),
      ),
    );
    expect(padding.padding, TvSafeArea.insets);
  });

  testWidgets('anything else inserts no overscan margin', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TvSafeArea(enabled: false, child: SizedBox.expand()),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(TvSafeArea),
        matching: find.byType(Padding),
      ),
      findsNothing,
    );
  });
```

Añade `import 'package:free_iptv_player/core/widgets/tv_safe_area.dart';`.

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart --plain-name overscan`
Expected: FAIL — no se resuelve `tv_safe_area.dart`.

- [ ] **Step 3: Escribir `TvSafeArea`**

Crea `lib/core/widgets/tv_safe_area.dart`:

```dart
import 'package:flutter/widgets.dart';

/// Keeps content out of the strip a television crops.
///
/// Panels overscan by up to 5% of each edge and the app cannot detect how
/// much. Android's guidance for a ten-foot layout is a 48 dp horizontal and
/// 27 dp vertical margin, which is what this applies. Without it the rail
/// sits half off the left edge of a real set.
class TvSafeArea extends StatelessWidget {
  const TvSafeArea({required this.enabled, required this.child, super.key});

  final bool enabled;
  final Widget child;

  static const EdgeInsets insets = EdgeInsets.symmetric(
    horizontal: 48,
    vertical: 27,
  );

  @override
  Widget build(BuildContext context) =>
      enabled ? Padding(padding: insets, child: child) : child;
}
```

- [ ] **Step 4: Aplicarlo en el shell**

En `lib/presentation/shell/app_shell.dart`, envuelve el contenido del `Stack`. **No** envuelvas el `AuraBackground`, que debe seguir sangrando hasta el borde, ni el reproductor, que es pantalla completa a propósito.

```dart
      body: AuraBackground(
        animate: !playerVisible,
        child: Stack(
          children: [
            TvSafeArea(
              enabled: deviceClass.isTv,
              child: hasNoPlaylists
                  ? const OnboardingScreen()
                  : usesRail
                        ? _RailLayout(destination: destination)
                        : _CompactLayout(destination: destination),
            ),

            // The player covers everything, navigation included, and
            // deliberately ignores the overscan margin: video fills the panel.
            IgnorePointer(
              // ... unchanged
```

Añade el import de `../../core/widgets/tv_safe_area.dart`.

- [ ] **Step 5: Verificar**

Run: `flutter test && flutter analyze`
Expected: PASS, sin issues.

- [ ] **Step 6: Commit**

```
git add lib/core/widgets/tv_safe_area.dart lib/presentation/shell/app_shell.dart \
        test/tv_navigation_test.dart
```

Mensaje: `feat: márgenes de overscan en televisor` — cuerpo señalando que el vídeo se deja sangrar a propósito y solo la interfaz se retranquea.

### Task 12: El reproductor responde al mando

**Files:**
- Create: `lib/presentation/screens/player/player_action.dart`
- Modify: `lib/presentation/screens/player/player_screen.dart:55-92`
- Test: `test/player_remote_test.dart`

**Interfaces:**
- Consumes: `DeviceClass` de la Task 4; `deviceClassProvider`.
- Produces: `enum PlayerAction { togglePlay, forward, back, volumeUp, volumeDown, toggleMute, toggleFullscreen, close }` y `PlayerAction? playerActionFor(LogicalKeyboardKey key, {required DeviceClass deviceClass})`.

- [ ] **Step 1: Escribir el test que falla**

`media_kit` necesita bibliotecas nativas que el harness de widget tests no tiene, así que `PlayerScreen` no se puede montar. La decisión de teclas se extrae a una función pura y se prueba esa. Crea `test/player_remote_test.dart`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/presentation/screens/player/player_action.dart';

void main() {
  PlayerAction? map(
    LogicalKeyboardKey key, {
    DeviceClass on = DeviceClass.tv,
  }) => playerActionFor(key, deviceClass: on);

  group('remote keys', () {
    test('the D-pad centre toggles play', () {
      expect(map(LogicalKeyboardKey.select), PlayerAction.togglePlay);
    });

    test('the media transport keys map to seeking', () {
      expect(map(LogicalKeyboardKey.mediaFastForward), PlayerAction.forward);
      expect(map(LogicalKeyboardKey.mediaRewind), PlayerAction.back);
    });

    test('escape closes the player', () {
      expect(map(LogicalKeyboardKey.escape), PlayerAction.close);
    });

    test('the Android back key is left to the shell', () {
      // BACK arrives as a `popRoute` navigation message, which the shell's
      // PopScope owns (Task 13). Handling it here as well would close the
      // player and then navigate home.
      expect(map(LogicalKeyboardKey.goBack), isNull);
    });

    test('a television yields up and down to focus traversal', () {
      // Televisions have their own volume on the remote, and the D-pad has to
      // stay free to move focus through the on-screen controls.
      expect(map(LogicalKeyboardKey.arrowUp), isNull);
      expect(map(LogicalKeyboardKey.arrowDown), isNull);
    });

    test('a desktop keeps arrow-key volume', () {
      expect(
        map(LogicalKeyboardKey.arrowUp, on: DeviceClass.desktop),
        PlayerAction.volumeUp,
      );
      expect(
        map(LogicalKeyboardKey.arrowDown, on: DeviceClass.desktop),
        PlayerAction.volumeDown,
      );
    });

    test('seeking works on every device class', () {
      for (final device in DeviceClass.values) {
        expect(
          map(LogicalKeyboardKey.arrowRight, on: device),
          PlayerAction.forward,
        );
      }
    });

    test('an unmapped key yields null so the app can handle it', () {
      expect(map(LogicalKeyboardKey.keyZ), isNull);
    });
  });
}
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/player_remote_test.dart`
Expected: FAIL — no se resuelve `player_action.dart`.

- [ ] **Step 3: Extraer la tabla de teclas**

Crea `lib/presentation/screens/player/player_action.dart`:

```dart
import 'package:flutter/services.dart';

import '../../../core/platform/device_class.dart';

/// What a key press asks the player to do.
///
/// Split out of `PlayerScreen` so the mapping is unit-testable: `media_kit`
/// needs native libraries the widget-test harness does not have, so the
/// screen itself cannot be pumped.
enum PlayerAction {
  togglePlay,
  forward,
  back,
  volumeUp,
  volumeDown,
  toggleMute,
  toggleFullscreen,
  close,
}

/// Maps a key to an action, or null to let the rest of the app handle it.
PlayerAction? playerActionFor(
  LogicalKeyboardKey key, {
  required DeviceClass deviceClass,
}) {
  // On a television the vertical D-pad has to stay free: the set has its own
  // volume keys, and up/down is how focus moves through the on-screen
  // controls. Swallowing them for volume traps the user on the video surface.
  if (deviceClass.isTv &&
      (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown)) {
    return null;
  }

  return switch (key) {
    LogicalKeyboardKey.space ||
    LogicalKeyboardKey.select ||
    LogicalKeyboardKey.enter ||
    LogicalKeyboardKey.numpadEnter ||
    LogicalKeyboardKey.mediaPlayPause ||
    LogicalKeyboardKey.mediaPlay ||
    LogicalKeyboardKey.mediaPause => PlayerAction.togglePlay,

    LogicalKeyboardKey.arrowRight ||
    LogicalKeyboardKey.mediaFastForward ||
    LogicalKeyboardKey.mediaTrackNext => PlayerAction.forward,

    LogicalKeyboardKey.arrowLeft ||
    LogicalKeyboardKey.mediaRewind ||
    LogicalKeyboardKey.mediaTrackPrevious => PlayerAction.back,

    LogicalKeyboardKey.arrowUp => PlayerAction.volumeUp,
    LogicalKeyboardKey.arrowDown => PlayerAction.volumeDown,
    LogicalKeyboardKey.keyM => PlayerAction.toggleMute,
    LogicalKeyboardKey.keyF => PlayerAction.toggleFullscreen,

    // NOT `goBack`: the hardware/remote BACK button reaches the app through
    // the navigation channel as `popRoute`, which the shell's PopScope owns
    // (Task 13). Mapping it here too would close the player AND then navigate
    // home, because PopScope would see the player already hidden and fall
    // through to its next branch.
    LogicalKeyboardKey.escape ||
    LogicalKeyboardKey.mediaStop => PlayerAction.close,

    _ => null,
  };
}
```

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/player_remote_test.dart`
Expected: PASS, 7 tests.

- [ ] **Step 5: Conectar en `PlayerScreen`**

Sustituye el `switch` de `_onKey` en `lib/presentation/screens/player/player_screen.dart` por:

```dart
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final action = playerActionFor(
      event.logicalKey,
      deviceClass: ref.read(deviceClassProvider),
    );
    if (action == null) return KeyEventResult.ignored;

    final controller = ref.read(playerControllerProvider.notifier);
    controller.wake();

    switch (action) {
      case PlayerAction.togglePlay:
        controller.togglePlay();
      case PlayerAction.forward:
        controller.skip(const Duration(seconds: 10));
      case PlayerAction.back:
        controller.skip(const Duration(seconds: -10));
      case PlayerAction.volumeUp:
        controller.adjustVolume(5);
      case PlayerAction.volumeDown:
        controller.adjustVolume(-5);
      case PlayerAction.toggleMute:
        final volume = ref.read(playerControllerProvider).volume;
        controller.setVolume(volume > 0 ? 0 : 100);
      case PlayerAction.toggleFullscreen:
        controller.toggleFullscreen();
      case PlayerAction.close:
        if (ref.read(playerControllerProvider).isFullscreen) {
          controller.setFullscreen(false);
        } else {
          _close();
        }
    }
    return KeyEventResult.handled;
  }
```

Añade los imports de `player_action.dart` y `../../providers/platform_providers.dart`.

Actualiza también el docstring de la clase, que hoy solo describe escritorio y móvil:

```dart
/// Input handling differs by device class:
///  * **Desktop** — arrow keys seek and change volume, space toggles play,
///    F / Escape handle fullscreen, and the mouse wakes the chrome.
///  * **Mobile** — vertical drags on the right half change volume and on the
///    left half change brightness, horizontal drags scrub, double-tap skips.
///  * **Television** — the D-pad seeks left and right and the centre toggles
///    play; up and down are left to focus traversal so the on-screen controls
///    stay reachable. BACK is handled by the shell, not here.
```

- [ ] **Step 6: Verificar**

Run: `flutter analyze && flutter test`
Expected: sin issues, todo verde.

- [ ] **Step 7: Commit**

```
git add lib/presentation/screens/player/player_action.dart \
        lib/presentation/screens/player/player_screen.dart \
        test/player_remote_test.dart
```

Mensaje: `feat: el reproductor responde al mando` — cuerpo explicando que la tabla se extrae a una función pura porque `media_kit` necesita bibliotecas nativas que el harness no tiene, y que en televisor arriba y abajo se ceden al recorrido de foco porque tragárselas dejaría al usuario atrapado sobre el vídeo.

### Task 13: BACK cierra el reproductor, no la aplicación

**Files:**
- Modify: `lib/presentation/shell/app_shell.dart`
- Test: `test/tv_navigation_test.dart`

**Interfaces:**
- Consumes: `playerVisibleProvider`, `playerControllerProvider` y `navigationProvider`, ya existentes; el helper `pumpTv` de la Task 8.
- Produces: ninguna API nueva.

- [ ] **Step 1: Escribir el test que falla**

Añade a `test/tv_navigation_test.dart`:

```dart
  testWidgets('BACK returns to Inicio instead of leaving the app', (
    tester,
  ) async {
    final container = await pumpTv(tester);

    await tester.tap(find.byTooltip('Canales'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(navigationProvider), AppDestination.channels);

    // The system back gesture, as the framework delivers it.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(container.read(navigationProvider), AppDestination.home);
  });
```

- [ ] **Step 2: Ejecutar el test y verificar que falla**

Run: `flutter test test/tv_navigation_test.dart --plain-name 'BACK returns to Inicio'`
Expected: FAIL — el destino sigue siendo `channels`, porque nadie intercepta el back.

- [ ] **Step 3: Implementar el `PopScope`**

En `lib/presentation/shell/app_shell.dart`, envuelve el `Scaffold` que devuelve `AppShell.build`:

```dart
    return PopScope(
      // The app has no router: the shell is one screen with a layered player,
      // so the framework has nothing to pop and BACK would leave the app
      // outright. Every level of "back" is therefore handled here.
      canPop: false,
      // `async` on purpose: `close()` has to be awaited. See below.
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. The player is layered over everything: close it first.
        if (ref.read(playerVisibleProvider)) {
          // AWAIT, and in this order. `close()` suspends three times before
          // it reaches `_player.stop()` — persisting progress, then leaving
          // fullscreen — so firing it unawaited and hiding immediately makes
          // the player UI vanish while audio keeps playing behind the shell.
          // This mirrors `PlayerScreen._close()`, which already gets it right.
          await ref.read(playerControllerProvider.notifier).close();
          ref.read(playerVisibleProvider.notifier).hide();
          return;
        }

        // 2. Anywhere but home returns home, which is what a television
        //    viewer expects from BACK.
        if (ref.read(navigationProvider) != AppDestination.home) {
          ref.read(navigationProvider.notifier).go(AppDestination.home);
          return;
        }

        // 3. Already home: leave. On Android this backgrounds the app and
        //    returns to the launcher.
        SystemNavigator.pop();
      },
      child: Scaffold(
        // ... unchanged
      ),
    );
```

Añade los imports de `package:flutter/services.dart` (por `SystemNavigator`) y de `../providers/player_providers.dart` si aún no está.

- [ ] **Step 4: Ejecutar el test y verificar que pasa**

Run: `flutter test test/tv_navigation_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```
git add lib/presentation/shell/app_shell.dart test/tv_navigation_test.dart
```

Mensaje: `fix: BACK cierra el reproductor en vez de salir de la app` — cuerpo explicando que la app no tiene router, así que el framework no tenía nada que hacer pop y BACK abandonaba la aplicación.

### Task 14: Empaquetado leanback

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml`
- Create: `android/app/src/main/res/drawable-xhdpi/tv_banner.png`
- Create: `tool/make_tv_banner.sh`

**Interfaces:**
- Consumes: `assets/brand/app_mark.png`.
- Produces: un APK que aparece en el lanzador de Android TV y Fire TV.

- [ ] **Step 1: Generar el banner**

El lanzador de Android TV exige un banner de 320×180; sin él la app se muestra rota. Crea `tool/make_tv_banner.sh`:

```bash
#!/usr/bin/env bash
# Builds the 320x180 Android TV launcher banner from the brand mark.
#
# The launcher requires this exact size and renders a broken tile without it.
# Regenerate after changing assets/brand/app_mark.png.
set -euo pipefail

cd "$(dirname "$0")/.."

out=android/app/src/main/res/drawable-xhdpi/tv_banner.png
mkdir -p "$(dirname "$out")"

# The mark is centred on the app's near-black canvas rather than scaled to
# fill, so the logo keeps its proportions.
magick -size 320x180 'xc:#08080A' \
  \( assets/brand/app_mark.png -resize 132x132 \) \
  -gravity center -composite \
  "$out"

echo "wrote $out"
```

Run: `chmod +x tool/make_tv_banner.sh && ./tool/make_tv_banner.sh`

Si `magick` no está instalado: `brew install imagemagick`. Verifica el resultado:

Run: `file android/app/src/main/res/drawable-xhdpi/tv_banner.png`
Expected: `PNG image data, 320 x 180`

- [ ] **Step 2: Modificar el manifest**

En `android/app/src/main/AndroidManifest.xml`, añade los `uses-feature` después de los `uses-permission` existentes:

```xml
    <!-- Television support. Every one of these is required="false" on
         purpose: the same APK serves phones, and a required feature would
         make Google Play hide the app from them. -->
    <uses-feature
        android:name="android.software.leanback"
        android:required="false"/>
    <uses-feature
        android:name="amazon.hardware.fire_tv"
        android:required="false"/>
    <!-- Televisions have no touchscreen and Fire TV sticks no microphone. -->
    <uses-feature
        android:name="android.hardware.touchscreen"
        android:required="false"/>
    <uses-feature
        android:name="android.hardware.microphone"
        android:required="false"/>
```

Añade el banner al elemento `<application>`, junto al `android:icon` que ya está:

```xml
        android:banner="@drawable/tv_banner"
```

Y añade el segundo `intent-filter` dentro de `<activity android:name=".MainActivity">`, después del que ya existe:

```xml
            <!-- Makes the app appear in the Android TV / Fire TV launcher.
                 The LAUNCHER filter above still serves phones. -->
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LEANBACK_LAUNCHER"/>
            </intent-filter>
```

**No** añadas `android:screenOrientation`: la orientación se fija desde Dart en la Task 4, porque el mismo APK sirve a móviles que conservan su rotación.

- [ ] **Step 3: Verificar que el manifest es válido y compila**

Run: `flutter build apk --debug`
Expected: build correcta. Un `uses-feature` o `intent-filter` mal formado falla aquí.

- [ ] **Step 4: Comprobar el manifest ya fusionado**

Run: `find build -name AndroidManifest.xml -path '*merged*' -exec grep -l LEANBACK_LAUNCHER {} \;`
Expected: al menos una ruta. Confirma que la categoría sobrevivió a la fusión de manifests.

- [ ] **Step 5: Commit**

```
git add android/app/src/main/AndroidManifest.xml \
        android/app/src/main/res/drawable-xhdpi/tv_banner.png \
        tool/make_tv_banner.sh
```

Mensaje: `feat: empaquetado para Android TV y Fire TV` — cuerpo señalando que todos los `uses-feature` van con `required=false` porque el mismo APK sirve a móviles y una feature requerida los excluiría de Google Play.

### Task 15: Verificación y documentación

**Files:**
- Modify: `README.md`
- Test: toda la suite

**Interfaces:**
- Consumes: todo lo anterior.

- [ ] **Step 1: Ejecutar la verificación completa**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test`
Expected: PASS todo.

Confirma que `test/classifiers_test.dart` sigue intacto desde antes del plan:

Run: `git log --oneline -- test/classifiers_test.dart`
Expected: ningún commit de este plan. Si aparece uno, la extracción de la fase 0 no fue neutra y hay que revisarla.

- [ ] **Step 2: Construir el APK de release**

Run: `flutter build apk --release --split-per-abi`
Expected: build correcta. El split importa: los Fire TV Stick son `armeabi-v7a` y `arm64-v8a`, y un APK universal con las bibliotecas de `media_kit` para todas las arquitecturas es innecesariamente grande para un sideload.

Run: `ls -lh build/app/outputs/flutter-apk/*.apk`
Anota los tamaños; van al README.

- [ ] **Step 3: Verificar en emulador de Android TV, si hay uno**

Run: `flutter emulators`

Si aparece un emulador de televisor, arráncalo y ejecuta `flutter run -d <id>`. Comprueba a mano estas cinco cosas, que ningún test cubre:

1. La app aparece en el lanzador con su banner.
2. El D-pad llega a cada sección del rail y a las tarjetas de cada fila.
3. El anillo de foco se distingue con claridad.
4. BACK cierra el reproductor y no la app; BACK en Inicio sí sale.
5. La interfaz no queda cortada por los bordes.

Si no hay emulador de televisor disponible, **dilo explícitamente en el informe final**: es una verificación pendiente, no una verificación superada.

- [ ] **Step 4: Documentar en el README**

Añade una sección de instalación en televisores, con la tabla de caducidades del spec:

```markdown
## Instalación en televisores

### Android TV, Google TV, Fire TV y Fire TV Stick

Soportado. Descarga el APK de tu arquitectura desde Releases (`arm64-v8a`
para la mayoría de televisores, `armeabi-v7a` para los Fire TV Stick más
antiguos) e instálalo por sideload:

    adb connect <ip-del-televisor>:5555
    adb install app-arm64-v8a-release.apk

En Fire TV hay que activar antes *Ajustes → Mi Fire TV → Opciones de
desarrollador → Depuración ADB*. En Android TV, *Ajustes → Sistema → Acerca
de → Compilación* pulsado siete veces, y luego *Opciones de desarrollador →
Depuración por USB*.

La aplicación se maneja entera con el mando: el D-pad mueve el foco, el botón
central reproduce y BACK cierra el reproductor.

**El Fire TV Stick de 2ª generación no está soportado**: usa Fire OS 5
(API 22), por debajo del `minSdk` de la aplicación.

### Apple TV, Samsung y LG

No soportados por esta aplicación: Flutter no compila para tvOS, Tizen ni
webOS. Hay clientes nativos en preparación para esas plataformas — ver
`docs/superpowers/specs/2026-08-21-tv-platforms-design.md`.

Mientras tanto, para un Apple TV puedes usar el AirPlay integrado desde la
versión de iOS o macOS.
```

- [ ] **Step 5: Commit**

```
git add README.md
```

Mensaje: `docs: instalación en Android TV y Fire TV` — cuerpo documentando el sideload por ADB, que el Fire TV Stick de 2ª generación queda fuera por `minSdk`, y que Apple TV, Samsung y LG necesitan los clientes nativos en preparación.

- [ ] **Step 6: Informe final**

Resume tres cosas por separado: qué se verificó automáticamente, qué se verificó en emulador y qué queda pendiente de hardware real. **No declares como probado nada que no se haya ejecutado.**

---

## Notas para quien ejecute el plan

- **El orden importa.** Las tasks 5 a 10 se construyen unas sobre otras: `Focusable` antes que las tarjetas, las tarjetas antes que el barrido de foco.
- **`test/classifiers_test.dart` no se toca nunca.** Si hay que modificarlo para que pase, la extracción de la fase 0 está mal hecha.
- **El riesgo vivo es la Task 9.** Si `cacheExtent` no basta con filas largas, para y aplica el plan B en lugar de subir el número indefinidamente.
- **La Task 10 es la más larga** y la única sin código literal para cada fichero, porque son trece ficheros con el mismo patrón repetido. El test de barrido es el criterio objetivo de si está terminada.
- **Dos paradas de foco sobre la misma acción es el error más fácil de cometer** en las tasks 7 y 10. Un `InkWell` ya es enfocable; envolverlo además en `Focusable` obliga al usuario a pulsar dos veces el D-pad para pasar de largo.
