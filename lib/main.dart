import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:media_kit/media_kit.dart';

import 'app.dart';
import 'core/platform/device_class.dart';
import 'core/platform/fullscreen_service.dart';
import 'data/local/database.dart';
import 'data/repositories/settings_repository_impl.dart';
import 'domain/repositories/settings_repository.dart';
import 'presentation/providers/platform_providers.dart';
import 'presentation/providers/repository_providers.dart';
import 'presentation/providers/settings_providers.dart';

/// Application entry point.
///
/// The single rule here: **nothing before `runApp` may be allowed to throw**.
/// An exception on this path does not show an error screen — Flutter never
/// gets to build one — it leaves a live process behind a black window, which
/// is indistinguishable from a hang and impossible for a user to report
/// usefully. Every startup step is therefore guarded and degrades to a
/// sensible default.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // media_kit registers its native backends here; it must run before any
  // Player is constructed.
  MediaKit.ensureInitialized();

  // The desktop window binding, needed before anything can ask for
  // fullscreen. No-op on mobile, and guarded because a failure here must not
  // cost the user the app — worst case the F key stops working.
  await _guard('ventana', FullscreenService.ensureInitialized);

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

  // The UI is Spanish-first and formats dates/numbers with `es_ES`.
  await _guard(
    'formatos de fecha',
    () => initializeDateFormatting('es_ES'),
  );

  // The design is dark-only; make the system chrome match on mobile.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF08080A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final database = AppDatabase();

  // Preferences are read before the first frame so the app opens straight
  // onto the playlist the user last chose, with no flash of "all lists".
  // Losing them costs the user a re-selection; failing to start costs them
  // the app, so a failure here is logged and shrugged off.
  var settings = const AppSettings();
  await _guard('preferencias', () async {
    settings = await SettingsRepositoryImpl(database).load();
  });

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        bootstrappedSettingsProvider.overrideWithValue(settings),
        deviceClassProvider.overrideWithValue(deviceClass),
      ],
      child: const FreeIptvPlayerApp(),
    ),
  );
}

/// Runs a start-up step, reporting any failure without aborting the launch.
///
/// In release there is no console attached, so the message also goes to the
/// system log (`log stream --predicate 'subsystem == "free_iptv_player"'`) and to stderr
/// for anyone running the binary from a terminal.
Future<void> _guard(String step, Future<void> Function() body) async {
  try {
    await body();
  } catch (error, stackTrace) {
    final message = 'fallo al inicializar «$step»: $error';
    developer.log(
      message,
      name: 'free_iptv_player.startup',
      error: error,
      stackTrace: stackTrace,
    );
    if (!kIsWeb) {
      // ignore: avoid_print
      stderr.writeln('[free_iptv_player] $message\n$stackTrace');
    }
  }
}
