import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';

void main() {
  DeviceClass resolve({
    bool isLeanback = false,
    bool isFireTv = false,
    bool isTelevisionUiMode = false,
    bool hasTouchscreen = true,
    HostPlatform platform = HostPlatform.android,
  }) => DeviceClassDetector.resolve(
    isLeanback: isLeanback,
    isFireTv: isFireTv,
    isTelevisionUiMode: isTelevisionUiMode,
    hasTouchscreen: hasTouchscreen,
    platform: platform,
  );

  group('DeviceClassDetector.resolve', () {
    test('the leanback feature means television', () {
      expect(resolve(isLeanback: true), DeviceClass.tv);
    });

    test('the Fire TV feature means television', () {
      expect(resolve(isFireTv: true), DeviceClass.tv);
    });

    test('a television ui mode means television', () {
      expect(resolve(isTelevisionUiMode: true), DeviceClass.tv);
    });

    test('an Android device with no touchscreen is a television', () {
      // Some set-top boxes report neither feature; this is the last tell.
      expect(resolve(hasTouchscreen: false), DeviceClass.tv);
    });

    test('a plain Android device is mobile', () {
      expect(resolve(), DeviceClass.mobile);
    });

    test('iOS is mobile', () {
      expect(resolve(platform: HostPlatform.ios), DeviceClass.mobile);
    });

    test('desktop is desktop', () {
      expect(resolve(platform: HostPlatform.desktop), DeviceClass.desktop);
    });

    test('a desktop with no touchscreen is still a desktop', () {
      // The no-touchscreen rule is Android-only on purpose. Applied
      // everywhere it would turn every desktop into a television.
      expect(
        resolve(hasTouchscreen: false, platform: HostPlatform.desktop),
        DeviceClass.desktop,
      );
    });
  });

  test('isTv is only true for tv', () {
    expect(DeviceClass.tv.isTv, isTrue);
    expect(DeviceClass.mobile.isTv, isFalse);
    expect(DeviceClass.desktop.isTv, isFalse);
  });
}
