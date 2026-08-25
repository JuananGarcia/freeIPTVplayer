import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/domain/repositories/playlist_repository.dart';
import 'package:free_iptv_player/presentation/providers/platform_providers.dart';
import 'package:free_iptv_player/presentation/providers/repository_providers.dart';
import 'package:free_iptv_player/presentation/shell/app_shell.dart';
import 'package:free_iptv_player/presentation/widgets/media_cards.dart';

const _playlist = '''
#EXTM3U
#EXTINF:-1 tvg-id="laliga.es" group-title="Deportes · Fútbol",Movistar LaLiga 4K
http://stream.example.com/laliga.m3u8
#EXTINF:-1 tvg-id="24h.es" group-title="Noticias · Nacional",RTVE 24H
http://stream.example.com/24h.m3u8
''';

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
    // 640x480 would fall to `compact` and get the phone tab bar, which is
    // unreachable with a remote.
    await pumpTv(tester, size: const Size(640, 480));

    // The rail exposes each destination by tooltip; the tab bar uses labels.
    expect(find.byTooltip('Canales'), findsOneWidget);
    expect(find.text('Mi lista'), findsNothing);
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
}
