import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';
import 'package:free_iptv_player/presentation/providers/repository_providers.dart';
import 'package:free_iptv_player/presentation/screens/channels/channels_screen.dart';
import 'package:free_iptv_player/presentation/screens/onboarding/onboarding_screen.dart';
import 'package:free_iptv_player/presentation/shell/app_shell.dart';

const _playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="laliga.es" group-title="Deportes · Fútbol",Movistar LaLiga 4K
http://stream.example.com/laliga.m3u8
#EXTINF:-1 tvg-id="24h.es" group-title="Noticias · Nacional",RTVE 24H
http://stream.example.com/24h.m3u8
#EXTINF:-1 tvg-id="france24.fr" group-title="Noticias · Internacional",France 24
http://stream.example.com/f24.m3u8
''';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  /// Boots the real shell against an in-memory database.
  ///
  /// The player is not exercised here: media_kit needs native libraries that
  /// are unavailable in the widget-test harness.
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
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
    await tester.pump();
    return container;
  }

  testWidgets('shows onboarding when there are no playlists', (tester) async {
    await pump(tester);
    await tester.pump();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Free IPTV Player'), findsOneWidget);
    expect(find.text('Añadir lista M3U'), findsOneWidget);
  });

  testWidgets('shows the rail layout once a playlist exists', (tester) async {
    final container = await pump(tester);
    await container
        .read(playlistRepositoryProvider)
        .addPlaylist(
          const PlaylistDraft.text(name: 'Prueba', content: _playlist),
        );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(OnboardingScreen), findsNothing);
    // The rail exposes each destination by tooltip.
    expect(find.byTooltip('Canales'), findsOneWidget);
    expect(find.byTooltip('Inicio'), findsOneWidget);
  });

  testWidgets('navigating to Canales lists the imported channels', (
    tester,
  ) async {
    final container = await pump(tester);
    await container
        .read(playlistRepositoryProvider)
        .addPlaylist(
          const PlaylistDraft.text(name: 'Prueba', content: _playlist),
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byTooltip('Canales'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ChannelsScreen), findsOneWidget);
    expect(find.text('Movistar LaLiga'), findsOneWidget);
    expect(find.text('RTVE 24H'), findsOneWidget);
    // The quality parsed out of "4K" in the title renders in its column.
    expect(find.text('4K'), findsWidgets);
    // Category chips are built from the real counts.
    expect(find.text('Deportes'), findsWidgets);
    expect(find.text('Noticias'), findsWidgets);
  });

  testWidgets('filtering by category narrows the list', (tester) async {
    final container = await pump(tester);
    await container
        .read(playlistRepositoryProvider)
        .addPlaylist(
          const PlaylistDraft.text(name: 'Prueba', content: _playlist),
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byTooltip('Canales'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tap the "Noticias" filter pill (the chip, not a group header).
    await tester.tap(find.text('Noticias').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('RTVE 24H'), findsOneWidget);
    expect(find.text('Movistar LaLiga'), findsNothing);
  });

  testWidgets('uses the bottom tab bar at compact widths', (tester) async {
    final container = await pump(tester, size: const Size(390, 844));
    await container
        .read(playlistRepositoryProvider)
        .addPlaylist(
          const PlaylistDraft.text(name: 'Prueba', content: _playlist),
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // No rail tooltips on compact; the tab bar shows text labels instead.
    expect(find.byTooltip('Canales'), findsNothing);
    expect(find.text('Mi lista'), findsOneWidget);
    expect(find.text('Cine'), findsOneWidget);
  });
}
