import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/data/local/database.dart';
import 'package:free_iptv_player/domain/entities/media_language.dart';
import 'package:free_iptv_player/presentation/providers/repository_providers.dart';
import 'package:free_iptv_player/presentation/providers/settings_providers.dart';
import 'package:free_iptv_player/presentation/screens/settings/widgets/preferences_panel.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: SingleChildScrollView(child: PreferencesPanel()),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('language preferences', () {
    testWidgets('the content language selector is on screen', (tester) async {
      await pumpPanel(tester);

      expect(find.text('Idioma preferido del contenido'), findsOneWidget);
      expect(find.text('Sin preferencia'), findsOneWidget);
      expect(find.text('Español'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Français'), findsOneWidget);
    });

    testWidgets('audio and subtitle sections are offered too', (tester) async {
      await pumpPanel(tester);

      expect(find.text('Audio preferido'), findsOneWidget);
      expect(find.text('Subtítulos'), findsOneWidget);
      expect(find.text('Reproducir el siguiente capítulo'), findsOneWidget);
    });

    testWidgets('picking a language updates and persists it', (tester) async {
      await pumpPanel(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PreferencesPanel)),
      );
      expect(container.read(settingsProvider).preferredContentLanguage, isNull);

      await tester.tap(find.text('Español'));
      await tester.pumpAndSettle();

      expect(
        container.read(settingsProvider).preferredContentLanguage,
        MediaLanguage.spanish,
      );

      // Written through to the database, so the choice survives a restart.
      final stored = await container.read(settingsRepositoryProvider).load();
      expect(stored.preferredContentLanguage, MediaLanguage.spanish);
    });

    testWidgets('tapping the active language clears it', (tester) async {
      await pumpPanel(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(PreferencesPanel)),
      );

      await tester.tap(find.text('Español'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Español'));
      await tester.pumpAndSettle();

      expect(container.read(settingsProvider).preferredContentLanguage, isNull);
    });
  });
}
