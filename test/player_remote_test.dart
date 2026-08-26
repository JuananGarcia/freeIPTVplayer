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

    test('a focused control on a television owns the whole D-pad', () {
      // Otherwise the transport bar can never be traversed or activated: this
      // handler runs below WidgetsApp's Shortcuts in the ancestor chain, so a
      // key it claims never becomes a DirectionalFocusIntent or an
      // ActivateIntent at all.
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.enter,
      ]) {
        expect(
          playerActionFor(
            key,
            deviceClass: DeviceClass.tv,
            chromeOwnsDpad: true,
          ),
          isNull,
          reason: '${key.debugName} must reach focus traversal',
        );
      }
    });

    test('the media keys keep seeking even then, so seeking is never lost', () {
      expect(
        playerActionFor(
          LogicalKeyboardKey.mediaFastForward,
          deviceClass: DeviceClass.tv,
          chromeOwnsDpad: true,
        ),
        PlayerAction.forward,
      );
      expect(
        playerActionFor(
          LogicalKeyboardKey.mediaRewind,
          deviceClass: DeviceClass.tv,
          chromeOwnsDpad: true,
        ),
        PlayerAction.back,
      );
    });

    test('a desktop is unaffected by chrome focus', () {
      // Only a television releases the D-pad; desktop keeps its keyboard
      // shortcuts whatever holds focus.
      expect(
        playerActionFor(
          LogicalKeyboardKey.arrowRight,
          deviceClass: DeviceClass.desktop,
          chromeOwnsDpad: true,
        ),
        PlayerAction.forward,
      );
      expect(
        playerActionFor(
          LogicalKeyboardKey.enter,
          deviceClass: DeviceClass.desktop,
          chromeOwnsDpad: true,
        ),
        PlayerAction.togglePlay,
      );
    });
  });

  group('key disposition', () {
    PlayerKeyResolution resolve(
      LogicalKeyboardKey key, {
      DeviceClass on = DeviceClass.tv,
      bool visible = true,
      bool focused = true,
    }) => resolvePlayerKey(
      key,
      deviceClass: on,
      controlsVisible: visible,
      chromeHasFocus: focused,
    );

    test('a focused chrome releases the D-pad to traversal', () {
      expect(
        resolve(LogicalKeyboardKey.arrowRight).disposition,
        PlayerKeyDisposition.release,
      );
      expect(
        resolve(LogicalKeyboardKey.select).disposition,
        PlayerKeyDisposition.release,
      );
    });

    test('a hidden chrome keeps left and right seeking', () {
      final left = resolve(LogicalKeyboardKey.arrowLeft, visible: false);
      expect(left.disposition, PlayerKeyDisposition.command);
      expect(left.action, PlayerAction.back);
    });

    test('a hidden chrome spends a vertical press on waking up', () {
      // Without this a viewer pressing up on a bare video surface would get
      // nothing at all: the controls are excluded from focus while hidden, so
      // traversal has no candidate to land on.
      expect(
        resolve(LogicalKeyboardKey.arrowUp, visible: false).disposition,
        PlayerKeyDisposition.wakeChrome,
      );
    });

    test('a chrome that is up but unfocused still seeks and can be entered', () {
      // The state right after the chrome comes back: focus is parked on the
      // player's own scope, not on a button.
      final right = resolve(LogicalKeyboardKey.arrowRight, focused: false);
      expect(right.disposition, PlayerKeyDisposition.command);
      expect(right.action, PlayerAction.forward);
      expect(
        resolve(LogicalKeyboardKey.arrowDown, focused: false).disposition,
        PlayerKeyDisposition.release,
      );
    });

    test('an unmapped key is always released, never swallowed', () {
      expect(
        resolve(LogicalKeyboardKey.keyZ, visible: false).disposition,
        PlayerKeyDisposition.release,
      );
      expect(
        resolve(LogicalKeyboardKey.tab, visible: false).disposition,
        PlayerKeyDisposition.release,
      );
    });

    test('desktop always commands, whatever the chrome is doing', () {
      for (final visible in [true, false]) {
        final result = resolve(
          LogicalKeyboardKey.arrowUp,
          on: DeviceClass.desktop,
          visible: visible,
        );
        expect(result.disposition, PlayerKeyDisposition.command);
        expect(result.action, PlayerAction.volumeUp);
      }
    });
  });
}
