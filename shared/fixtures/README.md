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
