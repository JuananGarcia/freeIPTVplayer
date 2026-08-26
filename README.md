<div align="center">

<img src="assets/brand/app_mark.png" width="128" alt="Free IPTV Player">

# Free IPTV Player

**Reproductor de listas IPTV M3U, libre y multiplataforma.**
Una sola base de código para Windows, macOS, Android, iOS y iPadOS.

[![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-f59e0b.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Plataformas](https://img.shields.io/badge/plataformas-Windows%20%C2%B7%20macOS%20%C2%B7%20Android%20%C2%B7%20iOS-333)](#descarga-e-instalación)
[![Tests](https://img.shields.io/badge/tests-suite%20en%20verde-4c1)](#desarrollo)

</div>

---

## Qué es

Free IPTV Player abre tus listas **M3U / M3U8** y las convierte en una
videoteca navegable: canales en directo agrupados por categoría e idioma,
películas y series detectadas automáticamente, favoritos, búsqueda global y
«continuar viendo».

> [!IMPORTANT]
> **La aplicación no incluye ni distribuye ningún contenido, canal o lista.**
> Es un reproductor vacío: tú aportas tu propia lista M3U, de un servicio al
> que estés suscrito o de una fuente pública y legal. Ver la
> [nota legal](#nota-legal).

### Lo que hace

| | |
|---|---|
| 📺 **Directo, cine y series** | Clasifica cada entrada de la lista sin que tengas que ordenar nada |
| 🗂️ **Categoría → idioma** | Los canales se agrupan por tipo y, dentro, por idioma de emisión |
| 🔎 **Búsqueda global** | Insensible a acentos y mayúsculas, sobre nombre y grupo |
| ⭐ **Favoritos** | Un toque para fijar lo que ves a diario |
| ⏯️ **Continuar viendo** | Retoma películas y episodios donde los dejaste |
| 📡 **Enviar a la tele** | Televisores DLNA/UPnP (Samsung, LG, Sony, Philips…) y **Apple TV por AirPlay** |
| 🎚️ **Pistas de audio y subtítulos** | Selector de pistas y preferencias de idioma persistentes |
| ⚡ **Listas enormes** | Inserción por lotes e índices en SQLite; el banco de pruebas cubre 12 000 canales |
| 🌑 **Interfaz espacial** | Lienzo casi negro, cristal desenfocado y acento ámbar |
| 🔒 **Sin servidor ni cuentas** | Sin analítica ni telemetría: tus listas nunca salen del dispositivo |

---

## Descarga e instalación

> [!NOTE]
> Los binarios se publican en la
> **[página de Releases](https://github.com/JuananGarcia/freeIPTVplayer/releases/latest)**.
> Si aún no hay ninguna versión publicada para tu sistema, usa
> [compilar desde el código fuente](#compilar-desde-el-código-fuente): funciona
> en las cinco plataformas y solo necesita Flutter.

### 🪟 Windows

1. Descarga `FreeIPTVPlayer-windows.zip` de la página de Releases.
2. Descomprime la carpeta donde quieras (por ejemplo `C:\Programas\FreeIPTVPlayer`).
3. Ejecuta **`FreeIPTVPlayer.exe`**.

Windows SmartScreen mostrará un aviso porque el ejecutable no está firmado con
un certificado de pago. Pulsa **Más información → Ejecutar de todas formas**.

### 🍎 macOS

1. Descarga `FreeIPTVPlayer-macos.zip` de la página de Releases.
2. Descomprime y arrastra **Free IPTV Player.app** a tu carpeta `Aplicaciones`.
3. La primera vez, ábrela con **clic derecho → Abrir** (no con doble clic).

Si macOS dice *«no se puede abrir porque no se ha podido verificar el
desarrollador»*, quita la marca de cuarentena y ábrela:

```bash
xattr -dr com.apple.quarantine "/Applications/Free IPTV Player.app"
open -a "Free IPTV Player"
```

### 🤖 Android

1. Descarga el `.apk` de la página de Releases.
2. Ábrelo desde el móvil y acepta **instalar desde orígenes desconocidos**
   cuando el sistema lo pida.

### 🍏 iOS / iPadOS

Apple no permite instalar aplicaciones fuera de la App Store sin firmarlas con
una cuenta de desarrollador, así que aquí no hay descarga directa. Compílala tú
mismo con tu propia cuenta (basta con una gratuita): clona el repositorio, abre
`ios/Runner.xcworkspace` en Xcode, selecciona tu equipo en
*Signing & Capabilities* y despliega a tu dispositivo. Con una cuenta gratuita
la instalación caduca a los siete días y hay que volver a desplegarla.

---

## Instalación en televisores

### Android TV, Google TV, Fire TV y Fire TV Stick

Soportado. Descarga el APK de tu arquitectura desde Releases (`arm64-v8a`
para la mayoría de televisores, `armeabi-v7a` para los Fire TV Stick más
antiguos) e instálalo por sideload:

```bash
adb connect <ip-del-televisor>:5555
adb install app-arm64-v8a-release.apk
```

Antes de conectar por ADB hay que activar la depuración en el televisor:

- **Fire TV**: *Ajustes → Mi Fire TV → Opciones de desarrollador → Depuración
  ADB*. Si ese menú no aparece, entra primero en *Ajustes → Mi Fire TV →
  Acerca de* y pulsa el nombre del dispositivo siete veces para revelarlo.
- **Android TV / Google TV**: *Ajustes → Sistema → Acerca de → Compilación*
  pulsado siete veces para desbloquear *Opciones de desarrollador*, y luego
  *Opciones de desarrollador → Depuración por USB* (algunos fabricantes la
  llaman *Depuración de red* o ya la muestran como *Depuración ADB*).

La aplicación se maneja **entera con el mando**: el D-pad mueve el foco, el
botón central reproduce y BACK cierra el reproductor — BACK en Inicio sí sale
de la app.

> [!WARNING]
> **El Fire TV Stick de 2ª generación no está soportado**: usa Fire OS 5
> (API 22), por debajo del `minSdk` de la aplicación.

### Apple TV, Samsung y LG

**No soportados por esta aplicación**: Flutter no compila para tvOS, Tizen ni
webOS. Hay clientes nativos diseñados para esas plataformas pero todavía sin
construir — ver
[`docs/superpowers/specs/2026-08-21-tv-platforms-design.md`](docs/superpowers/specs/2026-08-21-tv-platforms-design.md).

Mientras tanto, para un Apple TV puedes usar el AirPlay integrado desde la
versión de iOS o macOS — ver [Enviar a la tele](#enviar-a-la-tele).

### Caducidad del sideload

Ninguna de estas vías pasa por una tienda de aplicaciones, así que cada
plataforma impone su propia caducidad. Es una propiedad de cada sistema
operativo, no algo que este proyecto pueda resolver:

| Sistema | Vía | Caducidad |
|---|---|---|
| Android TV, Fire TV | sideload del APK | ninguna |
| Apple TV | sideload con Xcode | 7 días con cuenta gratuita, 1 año con cuenta de pago (99 €/año) |
| Samsung Tizen | Developer Mode + certificado Samsung | unos 90 días; hay que reinstalar |
| LG webOS | app Developer Mode de la LG Content Store | la sesión caduca y se renueva a mano |

Apple TV, Samsung y LG aparecen en la tabla porque forman parte del diseño en
preparación citado arriba; hoy mismo no hay ningún cliente nativo que
instalar en ellos.

---

## Compilar desde el código fuente

Funciona en las cinco plataformas y es la vía recomendada mientras no haya
binarios para tu sistema.

### Requisitos

- **[Flutter](https://docs.flutter.dev/get-started/install) 3.41 o superior**
  (incluye el SDK de Dart 3.11).
- Según el destino:
  - **Windows** → Visual Studio 2022 con la carga de trabajo *Desarrollo para
    escritorio con C++*.
  - **macOS / iOS** → Xcode 16 o superior.
  - **Android** → Android Studio o el SDK de Android por su cuenta.

Versiones mínimas de sistema en el dispositivo:

| Plataforma | Mínimo |
|---|---|
| macOS | 10.15 Catalina |
| iOS / iPadOS | 14.0 |
| Android | el `minSdk` que fije Flutter (API 21+) |
| Windows | 10 |

Comprueba que tienes todo con:

```bash
flutter doctor
```

### Pasos

```bash
git clone https://github.com/JuananGarcia/freeIPTVplayer.git
cd freeIPTVplayer

flutter pub get                       # dependencias
flutter run -d macos                  # o: windows · android · ios
```

El código generado de la base de datos está versionado, así que un clon
recién hecho arranca sin más. Solo hace falta regenerarlo si tocas el esquema:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Generar el ejecutable de distribución

```bash
flutter build windows --release                    # build/windows/x64/runner/Release/
flutter build macos   --release                    # build/macos/Build/Products/Release/
flutter build apk     --release --split-per-abi     # build/app/outputs/flutter-apk/
```

En iOS hay que firmar: abre `ios/Runner.xcworkspace` en Xcode, elige tu equipo
en *Signing & Capabilities* y compila desde ahí.

En Android, `--split-per-abi` genera un APK por arquitectura en vez de uno
universal con las bibliotecas nativas de `media_kit` para todas a la vez —
importa porque los Fire TV Stick son `armeabi-v7a` o `arm64-v8a` y descargar
de más no aporta nada en un sideload:

| APK | Tamaño |
|---|---|
| `app-armeabi-v7a-release.apk` | 32,3 MB |
| `app-arm64-v8a-release.apk` | 35,2 MB |
| `app-x86_64-release.apk` | 40,0 MB |

### macOS: instalación en un solo paso

El repositorio incluye un script que compila e instala la app en
`/Applications`:

```bash
./tool/install_macos.sh            # release
./tool/install_macos.sh --debug    # build de desarrollo
```

> El script compila en una copia bajo `/tmp` a propósito. Si el proyecto vive
> en `~/Documents`, iCloud Drive le añade atributos extendidos a los frameworks
> a mitad de compilación y `codesign` rechaza el paquete con *«resource fork,
> Finder information, or similar detritus not allowed»*. Tampoco vuelve a
> firmar con `codesign --deep`: hacerlo sobre una app de Flutter invalida las
> firmas de los frameworks anidados y la app arranca en negro, sin ningún error.

---

## Primeros pasos

Al abrirla por primera vez te pedirá una lista. Puedes añadirla de tres formas:

1. **Dirección remota** — la URL `.m3u` / `.m3u8` que te haya dado tu proveedor.
2. **Archivo local** — un `.m3u` guardado en el dispositivo.
3. **Pegar el contenido** directamente.

Para probar la aplicación sin ningún servicio de pago existen listas públicas y
legales, como las de [iptv-org](https://github.com/iptv-org/iptv). Por ejemplo,
los canales abiertos de España:

```
https://iptv-org.github.io/iptv/countries/es.m3u
```

Puedes tener **varias listas** y cambiar entre ellas desde la barra superior.

> [!TIP]
> **Tu lista no se comparte con nadie ni sale de tu equipo.** El detalle, con
> la lista completa de conexiones que abre la app, en
> [Privacidad](#privacidad-tus-listas-no-salen-de-tu-equipo).

### Controles del reproductor

| Escritorio | Móvil y tablet |
|---|---|
| `←` `→` — saltar ±10 s | Arrastre vertical (mitad derecha) — volumen |
| `↑` `↓` — volumen | Arrastre horizontal — buscar, con HUD |
| `Espacio` — reproducir / pausar | Doble toque — ±10 s |
| `F` — pantalla completa | Un toque — mostrar u ocultar controles |
| `M` — silenciar | |
| `Esc` — salir | |

Los controles se ocultan tras 2,6 segundos de inactividad, pero solo mientras
se está reproduciendo: en pausa el usuario los está mirando.

### Enviar a la tele

Pulsa el icono de emisión en el reproductor. La hoja lista los televisores
**DLNA/UPnP** que encuentre en tu red y, en iPhone, iPad y Mac, una entrada
**Apple TV (AirPlay)**.

En ambos casos no se reenvían píxeles: se le pasa al televisor la dirección
del stream y es él quien lo descarga y descodifica. Por eso un Apple TV puede
con un 4K HEVC que ahogaría al portátil, y por eso la batería del móvil no se
resiente.

> [!NOTE]
> **AirPlay reproduce HLS, MP4, MOV y MPEG-TS**, que es de lo que están hechos
> el directo y la mayoría del VOD. No abre **`.mkv`** ni direcciones **RTSP**:
> esos formatos los descodifica libmpv, cuya imagen AirPlay no puede ver. Si
> el contenido no es compatible, la app te lo dice antes de intentarlo en vez
> de fallar a media conexión. Para un `.mkv`, usa un televisor DLNA o el
> reproductor local.

---

## Privacidad: tus listas no salen de tu equipo

Free IPTV Player **no tiene servidor propio, ni cuentas, ni analítica, ni
telemetría, ni informes de fallos**. No existe ningún sitio al que la
aplicación pueda enviar tu lista, porque no hay backend al que enviarla.

Tus listas, favoritos, preferencias e historial de reproducción viven en una
base **SQLite local**, dentro del almacenamiento privado de la aplicación en tu
propio dispositivo. Nada de eso se sincroniza ni se sube.

Estas son **todas** las conexiones de red que la aplicación abre, sin
excepción:

| Destino | Cuándo | Qué se envía |
|---|---|---|
| La URL de lista que tú escribes | Al añadir o refrescar una lista | Una petición `GET` a tu proveedor, y solo a él |
| Las URLs de stream de tu lista | Al reproducir | La petición del vídeo, al servidor que indica tu lista |
| Las URLs de logos y carátulas de tu lista | Al pintar la interfaz | La petición de la imagen |
| `239.255.255.250:1900` | Al abrir el panel de «enviar a la tele» | Un `M-SEARCH` SSDP por multicast, **que no sale de tu red local** |
| Tu televisor DLNA | Al enviarle algo | Un SOAP con la URL del stream, **dentro de tu red local** |
| Tu Apple TV | Al enviarle algo por AirPlay | La sesión AirPlay del sistema, **dentro de tu red local** |
| `fonts.googleapis.com` | Solo el primer arranque | La descarga de las tres tipografías. No lleva ningún dato tuyo |

Puedes comprobarlo tú mismo: todo el código de red del proyecto está en
[`lib/data/remote/`](lib/data/remote/) — son tres archivos.

### Si vas a abrir un issue o mandar un PR

Las listas M3U **suelen llevar tu usuario y contraseña incrustados en la URL**
(`http://portal.example.com:8080/get.php?username=…&password=…`). Por eso:

- **Nunca adjuntes tu lista completa** ni una URL real de proveedor.
- Si hace falta un ejemplo, pega solo unas líneas `#EXTINF` y **sustituye la
  URL** por `http://example.com/stream`.
- El repositorio ignora `*.m3u`, `*.m3u8` y `*.sqlite` por defecto, y hay una
  carpeta `private/` reservada para tus pruebas locales que tampoco se sube.
  Aun así, revisa el diff antes de hacer commit.

---

## Cómo está construido

Clean Architecture en tres capas, con la dependencia apuntando siempre hacia
dentro: `presentation → domain ← data`.

```
lib/
├── main.dart                     Arranque: MediaKit, locale es_ES, chrome
├── app.dart                      MaterialApp + tema
│
├── core/                         Sin dependencias de dominio
│   ├── theme/                    Tokens de diseño (color, tipo, radios, motion)
│   ├── widgets/                  Cristal, aura, botones, artwork, barras
│   ├── utils/                    Breakpoints, formato de duración
│   └── error/                    Jerarquía sellada de Failure
│
├── domain/                       Puro Dart, sin Flutter ni Drift
│   ├── entities/                 ChannelEntity, MovieEntity, SeriesEntity,
│   │                             ProgressEntity, PlaylistEntity, PlayableMedia
│   └── repositories/             Contratos (interfaces abstractas)
│
├── data/
│   ├── local/                    Esquema Drift + código generado
│   ├── remote/                   Descarga y lectura de listas (Dio)
│   ├── services/                 M3uParserService, clasificadores
│   ├── mappers/                  Fila ↔ entidad
│   └── repositories/             Implementaciones de los contratos
│
└── presentation/
    ├── providers/                Riverpod: composición y estado
    ├── shell/                    Rail de escritorio, tab bar móvil, top bar
    ├── screens/                  home · channels · vod · player · settings
    │                             favorites · search · onboarding
    └── widgets/                  Tarjetas y carruseles compartidos
```

Además, un plugin local:

```
packages/airplay_cast/    AirPlay a un Apple TV (Swift, iOS + macOS)
```

media_kit descodifica con libmpv, que nunca pasa por AVFoundation, así que
AirPlay no tiene ninguna imagen que reenviar. El plugin resuelve eso igual que
el camino DLNA: le entrega la URL a un `AVPlayer` nativo con
`allowsExternalPlayback`, y es el Apple TV quien descarga y descodifica.

**Stack:** Flutter · Riverpod (estado) · Drift/SQLite (persistencia) ·
media_kit/libmpv (reproducción) · Dio (red) · window_manager (pantalla
completa en escritorio).

### El parser es el corazón, y las listas reales están rotas

`M3uParserService` no asume nada. Soporta comillas simples, dobles y valores
sin comillas; CRLF, BOM y líneas en blanco; `#EXTGRP`, `#EXTVLCOPT` y
`#EXTHTTP`; títulos con comas; entradas sin `#EXTINF`; y URLs duplicadas. Una
entrada malformada se cuenta y se salta — nunca aborta la importación.

**Clasificación Directo / Película / Serie**, en orden de fiabilidad:

| Señal | Resultado |
|---|---|
| `S03E04`, `2x05`, `Temporada 4 Capítulo 12` en el título | Serie |
| Ruta `/series/` o `/movie/` (portales Xtream) | Serie / Película |
| Extensión de archivo VOD (`.mkv`, `.mp4`…) | Película |
| `#EXTINF` con duración real > 60 s | Película |
| Todo lo demás | Directo |

Lo que **no** es señal, y costó caro descubrirlo importando una lista real de
336 canales:

- Un `group-title` que diga **«Cine»** no convierte un canal en película.
  *Movistar Estrenos* es un canal en directo que vive exactamente en ese grupo.
- Un `group-title` que diga **«Series»** tampoco. Los agregadores lo usan como
  *género* (`Classic;Comedy;Public;Series`); confiar en él llenó la videoteca
  con 29 series fantasma en una lista que no tiene ninguna.

### Detección de idioma: el `@feed` manda sobre el país

Los `tvg-id` reales siguen el patrón `Canal.<paísOrigen>@<feed>`. El feed es lo
que el espectador realmente oye:

```
3CatInfo.es@SD            → español
BobEsponja.de@ES          → español  (marca de origen alemán, feed español)
France24.fr@Spanish       → español  (marca francesa, feed español)
EWTN.us@SpainLatinAmerica → español
KTO.fr@SD                 → francés  (el feed no dice idioma → país de origen)
```

Leer el país de origen antes que el feed archivaba un tercio de una lista
española bajo alemán e inglés.

Igual de importante: **las palabras del `group-title` no son evidencia de
idioma**. Los agregadores escriben las categorías en inglés (`News;Public`)
independientemente del idioma de emisión, así que los *stop words* se buscan
solo en el título. Con esas dos correcciones, la lista de prueba pasó de
206 «desconocido» / 53 «inglés» a **332 de 336 correctamente en español**.

### Rendimiento con listas enormes

- Inserción **por lotes** (`batch`) al importar: segundos en vez de minutos.
- Columna `searchIndex` pre-normalizada (sin acentos, minúsculas) para que
  filtrar sea un `LIKE` indexado y no un `LOWER()` sobre cada fila.
- Índices compuestos sobre `(playlist_id, category, language, sort_index)`.
- Búsqueda global con *debounce* de 250 ms.
- `memCacheWidth` acotado en todo el artwork: una rejilla de logos de 40 px no
  debe guardar bitmaps de 1024 px en memoria.
- La lista agrupada se aplana a un índice virtual y se renderiza con
  `ListView.builder`, porque una lista de proveedor puede traer decenas de
  miles de canales. El banco de pruebas (`test/performance_benchmark_test.dart`)
  fija techos de latencia sobre una biblioteca sintética de 12 000 canales.

### Gestión de errores

Toda excepción de transporte (`DioException`, `FileSystemException`,
`SqliteException`) se traduce en la capa de datos a una subclase sellada de
`Failure` con el mensaje ya redactado en español. La presentación nunca ve un
tipo de infraestructura. Los errores de refresco se persisten en la lista y se
muestran en Ajustes, y un refresco fallido conserva el contenido anterior
reproducible en vez de vaciar la lista.

Los errores de libmpv se traducen a mensajes accionables: un 403 se explica
como suscripción caducada o límite de conexiones simultáneas, no como
`Failed to open stream`.

---

## Desarrollo

```bash
flutter analyze                    # sin incidencias
flutter test                       # 163 tests en verde, sin red (1 se salta: la importación real de abajo)

# importación real contra una lista pública (requiere conexión)
flutter test --dart-define=LIVE_TESTS=true test/live_import_test.dart

# regenerar el código de Drift tras tocar el esquema
dart run build_runner build --delete-conflicting-outputs
```

La cobertura son 32 tests de parser, 28 de repositorios contra SQLite en
memoria, 24 de clasificadores, 14 de enrutado de casting y compatibilidad
AirPlay, 8 de detección de deportes en directo, 5 de cabeceras HTTP por
stream, 9 de widget sobre el shell y los ajustes reales, 4 de rendimiento,
9 de detección de la clase de dispositivo (televisor, móvil o escritorio),
7 de la primitiva `Focusable`, 11 de navegación por mando en el shell
(D-pad, overscan, BACK) y 8 de mapeo de teclas del mando remoto, más 4 que
comprueban que las reglas compartidas de clasificación (`shared/rules/`) no
se han desviado de sus fixtures — 163 tests en total. Los tests de
repositorio sustituyen `databaseProvider` por una base en memoria y
ejercitan la pila completa sin dobles de prueba.

### Contribuir

Los *issues* y *pull requests* son bienvenidos. Si vas a mandar un PR:

1. `flutter analyze` sin incidencias y `flutter test` en verde.
2. Un test que falle antes del cambio y pase después, si arreglas un bug.
3. Mensajes de commit en formato `tipo: descripción`
   (`feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`).

Si tienes una lista M3U que la aplicación clasifica mal, abre un issue con un
puñado de líneas `#EXTINF` de ejemplo: es la información más útil que se puede
aportar a este proyecto. Antes de pegarlas, lee
[cómo hacerlo sin filtrar tus credenciales](#si-vas-a-abrir-un-issue-o-mandar-un-pr).

---

## Lo que todavía no hace

- **EPG / guía de programación.** El parser ya guarda `tvg-id` y el `x-tvg-url`
  de la cabecera, que es todo lo necesario para engancharle una guía XMLTV.
- **API JSON de Xtream Codes.** Se soportan sus URLs M3U, no su API.
- **Metadatos enriquecidos** (TMDB para sinopsis y carátulas): la capa VOD tiene
  los campos `plot`, `rating` y `posterUrl` preparados y sin poblar más allá de
  lo que traiga la propia lista.
- **Sincronización entre dispositivos** del historial de reproducción.
- **Tipografías empaquetadas.** `google_fonts` las descarga y cachea en el
  primer arranque; para funcionar sin conexión desde el minuto cero habría que
  meterlas en `assets/fonts/` y declararlas en `pubspec.yaml`.
- **Chromecast.** El casting cubre DLNA/UPnP y AirPlay; Chromecast usa un
  protocolo propietario que necesita el SDK de Google.
- **Gesto de brillo en móvil.** El arrastre vertical sobre la mitad izquierda
  muestra el HUD, pero todavía no está enganchado al canal de plataforma que
  cambiaría el brillo real de la pantalla.

---

## Nota legal

Free IPTV Player es **solo un reproductor**. No incluye, aloja, distribuye ni
enlaza a ningún canal, lista o contenido audiovisual, y no tiene ninguna lista
preconfigurada.

El contenido lo aporta cada persona usuaria, que es la única responsable de
tener derecho a acceder a él y de cumplir la legislación de su país. Los
autores del proyecto no se hacen responsables del uso que se le dé.

---

## Licencia

[MIT](LICENSE) — úsalo, modifícalo y distribúyelo libremente.
