# Free IPTV Player en televisores — diseño

Fecha: 2026-08-21
Estado: aprobado el reparto en subproyectos; pendiente el spec detallado de B y C

## Objetivo

Que la aplicación se pueda instalar y manejar con mando en los sistemas de
televisor con presencia real: Android TV, Google TV, Amazon Fire TV / Fire
Stick, Apple TV, Samsung (Tizen) y LG (webOS).

## Realidad de plataformas

Flutter 3.41.6 declara como objetivos `ios, android, linux, macos, web,
windows`. No hay `tvos`, `tizen` ni `webos`. Esto no es una restricción de
alcance elegida, es el límite del toolchain, y determina el reparto.

| Sistema | Alcanzable con Flutter | Tecnología nativa | Subproyecto |
|---|---|---|---|
| Android TV, Google TV | sí | Flutter (existente) | A |
| Fire TV, Fire TV Stick (Fire OS) | sí | Flutter (existente) | A |
| Nvidia Shield, Xiaomi, Sony/Philips/TCL/Hisense con Android TV | sí | Flutter (existente) | A |
| Apple TV | no | Swift + SwiftUI | B |
| Samsung (Tizen) | no | HTML5/TypeScript → `.wgt` | C |
| LG (webOS) | no | HTML5/TypeScript → `.ipk` | C |

Por qué no son alcanzables:

- **tvOS**: Flutter no lo soporta. Hasta ahora la única vía al Apple TV era
  el AirPlay de `packages/airplay_cast`, que envía el flujo desde iOS/macOS
  pero no instala nada en el televisor.
- **Tizen**: existe `flutter-tizen` (comunidad), pero `media_kit` depende de
  libmpv y no hay build para Tizen. Daría interfaz sin reproducción.
- **webOS**: sin soporte Flutter de ningún tipo.

Tizen y webOS son ambos plataformas de apps web con eventos de D-pad por
teclado. Eso permite colapsar cuatro codebases en tres: **un solo proyecto
TypeScript** que empaqueta para los dos, cambiando el manifest y la capa de
vídeo.

**Roku queda fuera** por decisión explícita: BrightScript/SceneGraph es una
cuarta tecnología que no reutiliza nada de las otras tres, y su presencia en
el mercado español es marginal.

## Reparto y orden

```
0 · contrato compartido   (bloquea a los tres)
        │
        ├── A · Android TV / Google TV / Fire TV   ← siguiente
        ├── B · Apple TV (tvOS)                    ┐ paralelizables
        └── C · Tizen + webOS                      ┘ entre sí
```

El 0 va primero porque A, B y C lo consumen. A va antes que B y C porque ya
está aprobado, cubre la mayor cuota de mercado y valida el contrato con un
consumidor real antes de que lo usen dos más.

Cada subproyecto lleva su propio spec y su propio plan de implementación.
Este documento detalla 0 y A; B y C quedan esbozados a nivel suficiente para
validar el reparto.

### Disposición en el repositorio

Un solo repositorio. Los tres proyectos conviven, porque el contrato
compartido pierde su razón de ser si hay que sincronizarlo entre repos:

```
/                     proyecto Flutter existente (subproyecto A)
  lib/ android/ ios/ macos/ windows/ packages/ test/
  shared/             contrato compartido (subproyecto 0)
  tv/appletv/         proyecto Xcode tvOS (subproyecto B)
  tv/web/             proyecto TypeScript Tizen + webOS (subproyecto C)
  tool/               scripts de build y empaquetado
```

`shared/` vive en la raíz y no dentro de `lib/` precisamente porque no
pertenece al proyecto Flutter: es consumido por los tres. Flutter lo declara
como asset; los otros dos lo leen en tiempo de build.

---

## Subproyecto 0 — contrato compartido

### Problema

No hay forma de compartir Dart con Swift ni con TypeScript. Pero el
conocimiento de dominio que costó iterar no está en la lógica, está en los
datos: `CategoryClassifier` y `LanguageClassifier` son listas de palabras
clave más un algoritmo de unas treinta líneas. Reimplementar las listas tres
veces garantiza que dentro de unos meses el mismo canal se clasifique de tres
maneras distintas.

### Diseño

```
shared/
  rules/categories.json     listas de keywords por MediaCategory, orden
                            significativo (kids antes de entertainment)
  rules/languages.json      idem para MediaLanguage
  rules/m3u-grammar.md      las reglas no obvias del parseo, como prosa
                            normativa: tvg-id con sufijo @feed, group-title
                            que miente sobre el tipo, cabeceras
                            #EXTVLCOPT por flujo, detección de series
  fixtures/                 playlists .m3u reales y su salida esperada
                            en .json
```

Los tres proyectos leen los **mismos** JSON y se prueban contra las
**mismas** fixtures. Solo se reimplementa el matcher, que es trivial y queda
cubierto por las fixtures compartidas.

`m3u-grammar.md` es prosa y no datos porque las cuatro reglas raras son
condicionales, no tablas; codificarlas como datos costaría más que
mantenerlas escritas y verificadas por fixture.

### Cambios en el proyecto Flutter

`CategoryClassifier` y `LanguageClassifier` pasan a cargar sus listas desde
`shared/rules/*.json`, declarado como asset. El algoritmo no cambia. Los
tests existentes (`test/classifiers_test.dart`) deben seguir pasando sin
tocarlos: es la comprobación de que la extracción no alteró comportamiento.

---

## Subproyecto A — Android TV, Google TV, Fire TV

### A.1 Detección de plataforma

`LayoutMode` se deriva hoy solo del ancho, y en televisor eso no sirve: un
panel 1080p a densidad 2.0 reporta 960×540 dp y cae en `medium`, mientras un
Fire TV Stick a densidad 1.5 reporta 1280×720 dp y cae en `expanded`. El
mismo salón, dos layouts.

Se añade `DeviceClass { tv, desktop, mobile }` como eje **independiente** del
ancho, en `lib/core/platform/device_class.dart`. Se resuelve una sola vez en
`main()` con el patrón `_guard` + override de provider que ya usa
`bootstrappedSettingsProvider`.

La detección va por `MethodChannel` contra `MainActivity.kt`, consultando
`PackageManager`:

- `android.software.leanback` → Android TV / Google TV
- `amazon.hardware.fire_tv` → Fire TV
- fallback si el canal falla: sin pantalla táctil y
  `uiMode == UI_MODE_TYPE_TELEVISION`

En `tv` se fuerza el layout de rail sea cual sea el ancho.

### A.2 El foco sustituye al hover

Es el grueso del trabajo. Hoy ningún elemento interactivo es enfocable:
`GestureDetector` y `MouseRegion` no participan en el recorrido de foco de
Flutter, así que un mando literalmente no tiene por dónde entrar. Censo
actual: 18 archivos, 23 `GestureDetector`, 7 `InkWell`, 22 `IconButton`.

`FocusableActionDetector` proporciona hover, foco y activación por
Enter/Select en un único widget: es la primitiva que falta. Se añade
`lib/core/widgets/focusable.dart` sobre ella y después:

- `HoverScale`, `HoverLift` y `SpatialCard`: el estado interno `_hovered`
  pasa a `_active = hovered || focused`. Con ratón el comportamiento queda
  idéntico.
- `PosterCard`, `LeadCard`, `ResumeCard`: igual, y sus `GestureDetector`
  desnudos pasan a enfocables y activables.
- Los `IconButton` ya son enfocables de serie; solo necesitan anillo visible.
- Anillo de foco legible a tres metros, reaprovechando el borde y el glow que
  ya define el diseño con la intensidad subida en `tv`.

### A.3 Recorrido del foco y arrastre del scroll

Un `FocusTraversalGroup` por región — rail, barra superior, cada fila — para
que arriba/abajo salte de fila e izquierda/derecha se mueva dentro de la
fila, que es el modelo mental estándar de televisor.

Punto delicado: `CarouselRow` usa un `ListView` perezoso y **el foco no puede
alcanzar lo que no se ha construido**. Se sube `cacheExtent` en `tv` y se
centra la tarjeta enfocada con `alignment: 0.5`.

Riesgo asumido: con listas de miles de canales el salto de foco puede
notarse. Plan B, si ocurre: que `CarouselRow` mantenga su propio índice
enfocado y anime el `ScrollController`. Es más código, así que no se hace
preventivamente.

### A.4 Reproductor con mando

`player_screen.dart` ya tiene un `_onKey` con atajos de teclado. Se extiende
con las teclas del mando: `select`, `mediaPlayPause`, `mediaFastForward`,
`mediaRewind` y `goBack`, que es como llega el BACK de Android.

Los gestos táctiles ya quedan desactivados solos, porque la condición es
`compact || isMobilePlatform` y un televisor no cumple ninguna.

Falta algo que hoy no existe: **BACK debe cerrar el reproductor, no la app**.
Como no hay router, se resuelve con `PopScope` en el shell.

Los controles del reproductor pasan a ser enfocables para que el D-pad
alcance la barra de progreso y el menú de pistas.

### A.5 Overscan

Los televisores recortan hasta un 5% del borde. Se añade un padding de
seguridad solo en `tv`. Es el detalle que se olvida siempre y el que deja el
rail medio fuera de pantalla.

### A.6 Empaquetado

En `android/app/src/main/AndroidManifest.xml`:

- `uses-feature` de `android.software.leanback`,
  `android.hardware.touchscreen` y `android.hardware.microphone`, los tres
  con `required="false"`, para no excluir ni televisores ni móviles
- `amazon.hardware.fire_tv` con `required="false"`
- un segundo `intent-filter` en `MainActivity` con
  `android.intent.category.LEANBACK_LAUNCHER`
- `android:banner` apuntando a un drawable de 320×180 generado a partir de
  `assets/brand/`. Sin banner el lanzador de Android TV muestra la app rota.

La orientación se bloquea en horizontal desde Dart cuando `DeviceClass.tv`,
no en el manifest, porque el mismo APK sirve para móviles.

Dos limitaciones que se documentan y no se resuelven:

- el `minSdk` actual deja fuera los Fire TV Stick de 2ª generación
  (Fire OS 5, API 22)
- el APK release sigue firmado con claves de depuración, así que en televisor
  también es sideload, igual que ya documenta el README

### A.7 Pruebas

- unitarias del fallback de `DeviceClass`
- widget tests que inyectan pulsaciones de D-pad con `tester.sendKeyEvent` y
  comprueban dónde acaba `primaryFocus`. Es la única forma real de verificar
  navegación por mando; encajan en `test/app_shell_test.dart`
- que BACK cierra el reproductor y no la aplicación
- `test/classifiers_test.dart` sin modificar, como red de seguridad de la
  extracción del subproyecto 0

---

## Subproyecto B — Apple TV (tvOS)

Esbozo. Su spec se escribe después del spike.

Swift + SwiftUI, que en tvOS trae el sistema de foco resuelto de serie: no
existe el problema de A.2.

**Spike bloqueante, antes del spec.** `AVPlayer` reproduce HLS (`.m3u8`) de
forma nativa, pero muchos proveedores IPTV sirven MPEG-TS crudo
(`.../live/usuario/clave/12345.ts`), que `AVPlayer` no reproduce. La
hipótesis es usar **TVVLCKit**, la build tvOS de VLCKit, que es la misma
clase de motor que el libmpv ya en uso. Confianza media: hay que verificar
que existe, se integra en un proyecto tvOS y reproduce un `.ts` crudo. Si
falla, el subproyecto B se cae y hay que rediseñarlo.

Persistencia: `UserDefaults` para preferencias, caché de la lista parseada en
disco como JSON.

## Subproyecto C — Samsung Tizen y LG webOS

Esbozo. Su spec se escribe después del de A.

Un proyecto TypeScript compartido, dos empaquetados: `config.xml` → `.wgt`
para Tizen, `appinfo.json` → `.ipk` para webOS. La capa de vídeo se abstrae
detrás de una interfaz con dos implementaciones: `AVPlay` en Tizen, elemento
`<video>` en webOS. Ambas manejan HLS y TS.

El D-pad llega como eventos `keydown` con códigos propios de cada plataforma;
se normaliza en un único mapa de teclas.

Persistencia: **IndexedDB**, no `localStorage`. Una fixture de 336 canales
cabría en `localStorage`, pero las listas IPTV reales traen entre 10.000 y
50.000 entradas y reventarían el límite de unos 5 MB.

---

## Alcance excluido en B y C

No se reimplementa la aplicación entera tres veces. El núcleo portado es:
listas por URL, canales con categorías, VOD y series, reproducción, progreso,
favoritos y búsqueda.

Queda fuera:

- **casting DLNA y AirPlay**, que no tiene sentido cuando la app ya se
  ejecuta en el televisor
- el selector de ficheros, porque en televisor no hay sistema de archivos
  utilizable; las listas se añaden solo por URL
- la gestión de ventanas de escritorio

## Distribución

Las tres vías nativas tienen caducidad, y es una propiedad de las
plataformas, no algo que este diseño pueda resolver. Solo se documenta con
claridad en el README:

| Sistema | Vía | Caducidad |
|---|---|---|
| Android TV, Fire TV | sideload del APK | ninguna |
| Apple TV | sideload con Xcode | 7 días con cuenta gratuita, 1 año con cuenta de pago (99 €/año) |
| Samsung Tizen | Developer Mode + certificado Samsung | unos 90 días, hay que reinstalar |
| LG webOS | app Developer Mode de la LG Content Store | la sesión caduca y se renueva a mano |

Un reproductor IPTV no pasa la App Store ni las tiendas de Samsung y LG, así
que en B y C la distribución es necesariamente compilar-tú-mismo.

## Riesgos

1. **TVVLCKit en tvOS** (alto, mitigado). Un spike lo resuelve antes de
   comprometer el spec de B.
2. **Foco en listas perezosas** (medio). Detectable en A.3, con plan B
   definido.
3. **Deriva entre las tres implementaciones** (medio). Es exactamente lo que
   el subproyecto 0 existe para evitar; el mecanismo son las fixtures
   compartidas.
4. **Sin hardware de pruebas** (medio, no mitigable desde aquí). No hay
   televisores disponibles en el entorno de desarrollo. A se puede verificar
   en emulador de Android TV; B en el simulador de tvOS de Xcode; C solo en
   los simuladores de Tizen Studio y webOS CLI, que no reproducen fielmente
   el rendimiento de vídeo del hardware real. La prueba final en el Fire
   Stick, el Apple TV y los televisores es del usuario.
