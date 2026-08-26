import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/presentation/screens/player/player_action.dart';

void main() {
  PlayerAction? map(
    LogicalKeyboardKey key, {
    DeviceClass on = DeviceClass.tv,
  }) => playerActionFor(key, deviceClass: on);

  group('remote keys', () {
    test('the D-pad centre toggles play', () {
      expect(map(LogicalKeyboardKey.select), PlayerAction.togglePlay);
    });

    test('the media transport keys map to seeking', () {
      expect(map(LogicalKeyboardKey.mediaFastForward), PlayerAction.forward);
      expect(map(LogicalKeyboardKey.mediaRewind), PlayerAction.back);
    });

    test('escape closes the player', () {
      expect(map(LogicalKeyboardKey.escape), PlayerAction.close);
    });

    test('the Android back key is left to the shell', () {
      // BACK arrives as a `popRoute` navigation message, which the shell's
      // PopScope owns (Task 13). Handling it here as well would close the
      // player and then navigate home.
      expect(map(LogicalKeyboardKey.goBack), isNull);
    });

    test('a television yields up and down to focus traversal', () {
      // Televisions have their own volume on the remote, and the D-pad has to
      // stay free to move focus through the on-screen controls.
      expect(map(LogicalKeyboardKey.arrowUp), isNull);
      expect(map(LogicalKeyboardKey.arrowDown), isNull);
    });

    test('a desktop keeps arrow-key volume', () {
      expect(
        map(LogicalKeyboardKey.arrowUp, on: DeviceClass.desktop),
        PlayerAction.volumeUp,
      );
      expect(
        map(LogicalKeyboardKey.arrowDown, on: DeviceClass.desktop),
        PlayerAction.volumeDown,
      );
    });

    test('seeking works on every device class', () {
      for (final device in DeviceClass.values) {
        expect(
          map(LogicalKeyboardKey.arrowRight, on: device),
          PlayerAction.forward,
        );
      }
    });

    test('an unmapped key yields null so the app can handle it', () {
      expect(map(LogicalKeyboardKey.keyZ), isNull);
    });
  });
}
