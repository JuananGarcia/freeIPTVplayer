import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which host platform the app is running on, as far as the decision below
/// cares. Passed in rather than read from [Platform] so that
/// [DeviceClassDetector.resolve] stays pure and every branch is testable.
enum HostPlatform { android, ios, desktop }

/// What kind of machine the app is running on.
///
/// Deliberately independent of screen width. A 1080p television reports
/// 960x540 dp at density 2.0 while a Fire TV Stick reports 1280x720 dp at
/// density 1.5, so the two land in different `LayoutMode` buckets despite
/// being the same living room. Width decides the layout; this decides the
/// input model.
enum DeviceClass {
  tv,
  desktop,
  mobile;

  bool get isTv => this == DeviceClass.tv;
}

abstract final class DeviceClassDetector {
  static const MethodChannel _channel = MethodChannel(
    'io.github.juanangarcia.freeiptvplayer/platform',
  );

  /// Asks the host what it is, degrading to what Dart alone can tell.
  ///
  /// Callers guard this: a failure must not cost the user the app for the
  /// sake of an input-model hint — worst case the D-pad affordances stay off.
  static Future<DeviceClass> detect() async {
    if (!kIsWeb && Platform.isAndroid) {
      final traits = await _channel.invokeMapMethod<String, bool>(
        'deviceTraits',
      );
      if (traits != null) {
        return resolve(
          isLeanback: traits['isLeanback'] ?? false,
          isFireTv: traits['isFireTv'] ?? false,
          isTelevisionUiMode: traits['isTelevisionUiMode'] ?? false,
          hasTouchscreen: traits['hasTouchscreen'] ?? true,
          platform: HostPlatform.android,
        );
      }
    }
    return fallback();
  }

  /// The decision itself. Pure, so the matrix of cases is unit-testable.
  static DeviceClass resolve({
    required bool isLeanback,
    required bool isFireTv,
    required bool isTelevisionUiMode,
    required bool hasTouchscreen,
    required HostPlatform platform,
  }) {
    if (isLeanback || isFireTv || isTelevisionUiMode) return DeviceClass.tv;

    // Some Android set-top boxes advertise neither feature. On Android the
    // absence of a touchscreen is the remaining tell. The rule is scoped to
    // Android on purpose: applied everywhere it would turn every desktop
    // without a touchscreen into a television.
    if (platform == HostPlatform.android && !hasTouchscreen) {
      return DeviceClass.tv;
    }

    return switch (platform) {
      HostPlatform.android || HostPlatform.ios => DeviceClass.mobile,
      HostPlatform.desktop => DeviceClass.desktop,
    };
  }

  /// What can be told without asking the host: used on every non-Android
  /// platform, and as the default before [detect] has run.
  static DeviceClass fallback() {
    if (kIsWeb) return DeviceClass.desktop;
    if (Platform.isAndroid || Platform.isIOS) return DeviceClass.mobile;
    return DeviceClass.desktop;
  }
}
