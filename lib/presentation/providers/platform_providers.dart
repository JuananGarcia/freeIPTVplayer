import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/device_class.dart';

/// What kind of machine this is.
///
/// Overridden in `main()` with the detected value, the same way
/// `bootstrappedSettingsProvider` is. The default keeps existing widget tests
/// working without an override; a test that exercises television behaviour
/// overrides it to [DeviceClass.tv].
final deviceClassProvider = Provider<DeviceClass>(
  (ref) => DeviceClassDetector.fallback(),
);
