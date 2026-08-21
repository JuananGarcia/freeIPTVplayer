import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/cast_repository_impl.dart';
import '../../domain/entities/cast_device.dart';
import '../../domain/repositories/cast_repository.dart';

final castRepositoryProvider = Provider<CastRepository>((ref) {
  final repository = CastRepositoryImpl();
  ref.onDispose(repository.dispose);
  return repository;
});

/// Receivers found on the network.
final castDevicesProvider = StreamProvider<List<CastDevice>>(
  (ref) => ref.watch(castRepositoryProvider).devices,
);

/// The active cast session, or null when playing in the app.
final castSessionProvider = StreamProvider<CastSession?>(
  (ref) => ref.watch(castRepositoryProvider).session,
);

/// True while a TV is playing our stream.
final isCastingProvider = Provider<bool>(
  (ref) => ref.watch(castSessionProvider).valueOrNull?.isActive ?? false,
);

/// Whether the system AirPlay picker should be offered alongside the DLNA
/// list. AirPlay is the only route to an Apple TV, and it is a system UI on
/// Apple platforms rather than something the app can enumerate.
final supportsAirPlayProvider = Provider<bool>((ref) {
  if (kIsWeb) return false;
  return Platform.isIOS || Platform.isMacOS;
});

/// Tracks a discovery sweep so the sheet can show a spinner.
class CastScanNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  Future<void> scan() async {
    if (state) return;
    state = true;
    var disposed = false;
    ref.onDispose(() => disposed = true);
    try {
      await ref.read(castRepositoryProvider).discover();
    } finally {
      // The sweep outlives a sheet the user closed early; writing to a
      // disposed notifier would throw.
      if (!disposed) state = false;
    }
  }
}

final castScanningProvider = NotifierProvider<CastScanNotifier, bool>(
  CastScanNotifier.new,
);
