# Gramática M3U — reglas normativas para los tres clientes

Este documento es normativo. Las tres implementaciones (Flutter, Apple TV,
Tizen/webOS) deben cumplirlo y verificarse contra `shared/fixtures/`.

## 1. Cascada de prioridad de señales

La clasificación de idioma consulta múltiples fuentes de evidencia en un orden
fijo. **El primer formato que responda gana; los posteriores nunca se consultan.**

El orden es:

0. **Atributo `tvg-language`** — gana **solo si resuelve** a un idioma conocido.
   Se busca el token en `codeTags` y luego en `countryWords`. Si no resuelve
   (valor inválido o no reconocido), la cascada continúa como si el atributo no
   estuviera.
1. **Escritura árabe** — en cualquier lugar del título
2. **Etiqueta explícita** — puede adoptar varias formas:
   - **Etiqueta con delimitadores**: `|ES|`, `[EN]`, `(FR)` — pueden aparecer en
     **cualquier lugar** del título o el grupo. Se consulta el título primero.
   - **Prefijo con signo**: `ES:` o `ES -` — **solo al principio** del título o el
     grupo
3. **El `tvg-id`** — su estructura es `Marca.<paísOrigen>@<feed>`
4. **Palabra de país o idioma** — en título **o** grupo combinados
5. **Stop word de idioma** — **solo en el título**, nunca en el grupo

Esta cascada es lo que diferencia a los tres clientes. Una implementación
ingenua (sin cascada) clasificaría diferente de una que respete el orden.
Ejemplo: un título `|FR| BobEsponja` con `tvgId: 'BobEsponja.de@ES'` debe ser
**francés** — la etiqueta explícita (paso 2) gana sobre el feed del tvg-id
(paso 3).

## 2. El `tvg-id` se lee `Marca.<paísOrigen>@<feed>`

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

## 3. El `group-title` miente sobre el idioma

Los agregadores escriben los `group-title` en inglés independientemente del
idioma en que emita el canal: `News;Public`, `Movies;Series`. Por eso las
palabras características de idioma (`stopWords`) se buscan **solo en el
título**, nunca en el grupo.

Las palabras de país (`countryWords`) sí se buscan en ambos: `Mexico | General`
es evidencia legítima.

## 4. El `group-title` también miente sobre el tipo

El grupo dice `Series` y el contenido es una película, o al contrario. La
categoría se resuelve por el grupo primero y por el nombre del canal después,
pero el tipo (directo / película / serie) se decide por la forma del título y
de la URL, no por el grupo.

## 5. Las cabeceras HTTP van por flujo

Un `#EXTINF` puede llevar `#EXTVLCOPT:http-user-agent=…` y
`#EXTVLCOPT:http-referrer=…` en las líneas siguientes. Son **por flujo** y hay
que propagarlas hasta la petición de reproducción. No hacerlo produce 403
intermitentes que parecen fallos de red.

## 6. Normalización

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
