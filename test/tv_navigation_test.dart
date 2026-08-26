import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/domain/entities/channel_entity.dart';
import 'package:free_iptv_player/domain/entities/media_category.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';
import 'package:free_iptv_player/presentation/providers/platform_providers.dart';
import 'package:free_iptv_player/presentation/providers/repository_providers.dart';
import 'package:free_iptv_player/presentation/screens/channels/widgets/channel_row.dart';
import 'package:free_iptv_player/presentation/shell/app_destination.dart';
import 'package:free_iptv_player/presentation/shell/app_rail.dart';
import 'package:free_iptv_player/presentation/shell/app_shell.dart';
import 'package:free_iptv_player/presentation/shell/navigation_provider.dart';
import 'package:free_iptv_player/presentation/widgets/carousel_row.dart';
import 'package:free_iptv_player/presentation/widgets/media_cards.dart';
import 'package:free_iptv_player/core/widgets/focus_ring.dart';
import 'package:free_iptv_player/core/widgets/tv_safe_area.dart';

const _playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="laliga.es" group-title="Deportes · Fútbol",Movistar LaLiga 4K
http://stream.example.com/laliga.m3u8
#EXTINF:-1 tvg-id="24h.es" group-title="Noticias · Nacional",RTVE 24H
http://stream.example.com/24h.m3u8
''';

/// `Focusable` builds a `Focus` widget holding the node that actually
/// receives focus, but `Tooltip`/`Semantics`/observe-only `Focus`es above it
/// (see e.g. `ChannelListRow`) have no node of their own — so this picks the
/// one `Focus` under [ancestor] that owns an explicit node, rather than
/// assuming a fixed position in the tree. Works for any ancestor finder
/// (a tooltip, a widget type, ...), which is what lets the arrow-key tests
/// below seed a starting focus: `inDirection` needs one, since
/// `DirectionalFocusAction.invoke` calls `primaryFocus!.focusInDirection`.
FocusNode focusNodeUnder(WidgetTester tester, Finder ancestor) => tester
    .widgetList<Focus>(find.descendant(of: ancestor, matching: find.byType(Focus)))
    .map((focus) => focus.focusNode)
    .whereType<FocusNode>()
    .first;

void main() {
  // The rendered shell includes a LiveClock, which needs locale data even
  // for the fixed 24h `es_ES` format it uses.
  setUpAll(() => initializeDateFormatting('es_ES'));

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
    // 690 dp is deliberately below the `medium` breakpoint of 700
    // (core/utils/responsive.dart), so width alone would put this in
    // `compact` and hand it the floating phone tab bar — unreachable with a
    // remote. The rail must win anyway because DeviceClass says television.
    //
    // The height is 600 rather than 480: TvSafeArea's overscan margin removes
    // 27 dp off the top and bottom (54 dp total), and at 480 that leaves
    // AppRail's column only 426 dp to lay out in, which overflows it by
    // 44 dp (verified directly — dropping to 480 here reproduces that
    // overflow). 600 leaves enough headroom after the overscan inset for the
    // rail to fit.
    await pumpTv(tester, size: const Size(690, 600));

    // The rail exposes each destination by tooltip; the tab bar uses labels.
    expect(find.byTooltip('Canales'), findsOneWidget);
    expect(find.text('Mi lista'), findsNothing);
  });

  testWidgets('D-pad movement through the rail is purely geometric', (
    tester,
  ) async {
    await pumpTv(tester);

    final canales = focusNodeUnder(tester, find.byTooltip('Canales'));
    final cine = focusNodeUnder(tester, find.byTooltip('Cine'));

    canales.requestFocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, canales);

    // Down is purely geometric (`inDirection` walks the nearest FocusScope's
    // descendants, not the FocusTraversalGroup) — the rail is a vertical
    // strip, so the next item below "Canales" is "Cine".
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, cine);

    // Right leaves the rail: `inDirection` searches the whole nearest
    // FocusScope, and the home screen's content already has a focusable
    // target (a Material `InkWell`-backed button — e.g. the hero carousel's
    // "Ver ahora" — which is focusable natively, independently of the
    // `Focusable` wrapper Tasks 6/7 added to the media cards).
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    final afterRight = FocusManager.instance.primaryFocus;
    expect(afterRight, isNot(cine));

    var leftTheRail = true;
    afterRight?.context?.visitAncestorElements((element) {
      if (element.widget is AppRail) {
        leftTheRail = false;
        return false;
      }
      return true;
    });
    expect(
      leftTheRail,
      isTrue,
      reason: 'expected focus to move past AppRail into the content area',
    );
  });

  testWidgets('the rail item keeps its 48 x 48 square under the focus ring', (
    tester,
  ) async {
    // `FocusRing`'s border is not paint-only — `BoxDecoration.padding` returns
    // `border.dimensions` (box_decoration.dart:220) — and it is unconditional,
    // transparent rather than absent when unfocused. Inside a `Stack` capped at
    // 48 dp that turned the design's square into 48 x 43 on a television,
    // focused or not.
    await pumpTv(tester);

    final sizes = tester
        .widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byTooltip('Canales'),
            matching: find.byType(AnimatedContainer),
          ),
        )
        .map((widget) => tester.getSize(find.byWidget(widget)))
        .toList();

    expect(
      sizes,
      contains(const Size(48, 48)),
      reason: 'the rounded square must not be squeezed by the ring',
    );
    // And the ring around it is the square plus its own border on both sides.
    expect(
      sizes,
      contains(const Size(48 + FocusRing.strongInset, 48 + FocusRing.strongInset)),
    );
  });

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
            gap: 300,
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

    // A wide gap (stride 420 px) exceeds ListView's default 250 px cache
    // extent. Flutter's default directional-traversal callback already calls
    // `Scrollable.ensureVisible` after every focus move, which self-sustains
    // a single-step D-pad walk as long as the next card's stride fits inside
    // the cache margin — but once the stride is wider than that margin, the
    // next card is never built and focus dies at the edge of the built
    // range. Ten presses walk well past where that happens.
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, isNotEmpty);
    expect(taps.single, greaterThan(4), reason: 'focus walked past the fold');
  });

  testWidgets('every section of the shell has reachable focus stops', (
    tester,
  ) async {
    await pumpTv(tester);

    // A remote sends arrows, not Tab — `inDirection` is purely geometric and
    // draws its candidates from the nearest `FocusScope`'s
    // `traversalDescendants` (focus_traversal.dart:1323), a code path
    // `FocusTraversalGroup` does not confine, unlike group-aware Tab
    // traversal. So the sweep has to move with arrows to be evidence about
    // what a remote can reach, and it has to use more than one direction —
    // a real remote moves down, right, up and left.
    focusNodeUnder(tester, find.byTooltip('Canales')).requestFocus();
    await tester.pump();

    final visited = <int>{};
    // Walks down the rail (Cine, Favoritos, Buscar, Ajustes), drops into the
    // content column, then works the hero band (its "Ver ahora"/"Detalles"
    // buttons and pagination dots) with right/down/up before climbing back
    // up the rail past the seed to Home. `directionalTraversalEdgeBehavior`
    // defaults to `TraversalEdgeBehavior.stop` (focus_manager.dart:1361), so
    // presses past an edge are harmless no-ops that simply hold position —
    // several are kept here on purpose, the way a remote user overshooting
    // a list edge would.
    final sequence = [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
    ];
    for (final key in sequence) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      final node = FocusManager.instance.primaryFocus;
      if (node != null) visited.add(identityHashCode(node));
    }

    // Observed with this exact fixture and path: 11 distinct stops (the
    // rail's Home/Cine/Favoritos/Buscar/Ajustes plus the seeded Canales,
    // the hero's "Ver ahora"/"Detalles" buttons and its two pagination
    // dots, and the single live-sports card this playlist produces) — every
    // focusable thing this screen renders for this fixture, confirmed by
    // walking it directly rather than assuming a fixed number. If a future
    // change makes some of that unreachable, this threshold must NOT be
    // lowered to compensate — that reintroduces exactly the blind spot this
    // test exists to close. Instead, treat the drop as a bug report.
    expect(visited.length, greaterThanOrEqualTo(11));
  });

  testWidgets('LeadCard exposes "Detalles" as a reachable focus stop', (
    tester,
  ) async {
    // `GhostButton` had no focus node before this task, so a D-pad could
    // reach "Reproducir" but never "Detalles" next to it — Task 7's
    // implementer found this gap and correctly left it for this task.
    var detailsTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LeadCard(
            title: 'Título',
            meta: '2024',
            synopsis: null,
            artworkUrl: null,
            onPlay: () {},
            onDetails: () => detailsTapped = true,
          ),
        ),
      ),
    );
    await tester.pump();

    // First stop: "Reproducir" (AmberButton). It focuses via a bare
    // `InkWell`, which creates its own internal FocusNode rather than
    // exposing one through a `Focus.focusNode` the way `Focusable` does, so
    // `focusNodeUnder` has nothing to call `requestFocus()` on here — Tab is
    // the only way to seed this test, not a stand-in for what is actually
    // being verified below.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    // Second stop: "Detalles" (GhostButton), reached with an arrow — this is
    // the real assertion: "Reproducir" and "Detalles" sit side by side in a
    // `Row`, so a D-pad user would reach it with arrowRight, not Tab.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(detailsTapped, isTrue);
  });

  group('ChannelListRow whole-row tap', () {
    // Regression coverage for Task 10: converting the row's outer
    // `GestureDetector` into an observe-only `Focus` (so the row itself is
    // not a D-pad stop) originally dropped `onTap` entirely, silently
    // breaking click-to-play everywhere but the small amber chip.

    const channel = ChannelEntity(
      id: 1,
      playlistId: 1,
      name: 'RTVE 24H',
      url: 'http://stream.example.com/24h.m3u8',
      category: MediaCategory.news,
      language: MediaLanguage.spanish,
    );

    testWidgets('tapping anywhere in the row plays the channel', (
      tester,
    ) async {
      var played = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChannelListRow(
              channel: channel,
              onPlay: () => played = true,
              onToggleFavorite: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      // Tap the channel name, well away from the favourite toggle and the
      // amber play chip, which both live at the trailing edge of the row.
      await tester.tap(find.text('RTVE 24H'));
      await tester.pump();

      expect(played, isTrue);
    });

    testWidgets('tapping the favourite toggle favourites without playing', (
      tester,
    ) async {
      var played = false;
      var toggled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChannelListRow(
              channel: channel,
              onPlay: () => played = true,
              onToggleFavorite: () => toggled = true,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.bookmark_outline_rounded));
      await tester.pump();

      expect(toggled, isTrue);
      expect(
        played,
        isFalse,
        reason:
            'the favourite toggle is a descendant of the row\'s tap '
            'handler; the gesture arena must resolve in its favour',
      );
    });
  });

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
}
