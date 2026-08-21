import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/airplay_cast_repository.dart';
import '../../data/repositories/cast_repository_impl.dart';
import '../../data/repositories/cast_router_repository.dart';
import '../../domain/entities/cast_device.dart';
import '../../domain/repositories/cast_repository.dart';

/// Every casting protocol this build can speak, behind one contract.
///
/// DLNA everywhere; AirPlay only where it exists. The router drops the
/// unsupported backend at construction, so a Windows build never shows an
/// Apple TV entry it could not honour.
final castRepositoryProvider = Provider<CastRepository>((ref) {
  final repository = CastRouterRepository(
    backends: {
      CastProtocol.dlna: CastRepositoryImpl(),
      CastProtocol.airplay: AirPlayCastRepository(),
    },
  );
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

/// Whether this build can reach an Apple TV at all.
///
/// AirPlay receivers cannot be enumerated by third-party apps, so the sheet
/// offers a single standing entry that opens Apple's own picker.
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
