import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart' show SubtitleTrack;

import 'package:free_iptv_player/core/platform/device_class.dart';
import 'package:free_iptv_player/core/theme/app_theme.dart';
import 'package:free_iptv_player/presentation/providers/platform_providers.dart';
import 'package:free_iptv_player/presentation/providers/player_providers.dart';
import 'package:free_iptv_player/presentation/screens/player/player_action.dart';
import 'package:free_iptv_player/presentation/screens/player/widgets/player_controls.dart';

/// A `PlayerController` that never builds a `media_kit` `Player`.
///
/// `PlayerScreen` itself cannot be pumped — `VideoController` needs the native
/// libraries the widget-test harness does not have — but `PlayerControls` can,
/// and it is the half of the player that has to be reachable with a D-pad.
class _StubController extends PlayerController {
  @override
  PlayerState build() => _chromeState;
}

/// A film with a subtitle choice, so the track menu button renders.
final _chromeState = PlayerState(
  duration: const Duration(minutes: 90),
  position: const Duration(minutes: 10),
  tracks: PlayerTracks(subtitle: [SubtitleTrack.no(), SubtitleTrack.auto()]),
);

void main() {
  /// Rebuilds the focus wiring of `PlayerScreen.build` around the real chrome.
  ///
  /// Everything about focus here is copied from `PlayerScreen`: its own
  /// `FocusScope` carrying the key handler, `ExcludeFocus` over the chrome
  /// while it is hidden, and `ExcludeFocus` over the shell content behind it.
  /// The video surface and the gesture layer are left out because they hold no
  /// focus nodes.
  late void Function(bool visible) setChromeVisible;

  Future<FocusScopeNode> pumpPlayer(
    WidgetTester tester, {
    DeviceClass deviceClass = DeviceClass.tv,
    List<LogicalKeyboardKey>? keysSeen,
  }) async {
    tester.view
      ..physicalSize = const Size(1280, 720)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final scope = FocusScopeNode(debugLabel: 'player');
    addTearDown(scope.dispose);
    var controlsVisible = true;

    // `PlayerScreen.initState`'s safety net, verbatim.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scope.hasFocus) scope.requestScopeFocus();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceClassProvider.overrideWithValue(deviceClass),
          playerControllerProvider.overrideWith(_StubController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Stack(
              children: [
                // Stands in for the shell the player is layered over.
                ExcludeFocus(
                  child: Column(
                    children: [
                      TextButton(onPressed: () {}, child: const Text('rail-1')),
                      TextButton(onPressed: () {}, child: const Text('rail-2')),
                    ],
                  ),
                ),
                FocusScope(
                  node: scope,
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent) keysSeen?.add(event.logicalKey);
                    return KeyEventResult.ignored;
                  },
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      setChromeVisible = (visible) =>
                          setState(() => controlsVisible = visible);
                      return ExcludeFocus(
                        excluding: !controlsVisible,
                        child: PlayerControls(
                          state: _chromeState,
                          onClose: () {},
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return scope;
  }

  /// The tooltip of the control that currently holds focus, if any.
  String? focusedTooltip(WidgetTester tester) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return null;
    for (final tooltip in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
      final matches = find.descendant(
        of: find.byWidget(tooltip),
        matching: find.byElementPredicate((element) => element == context),
      );
      if (matches.evaluate().isNotEmpty) return tooltip.message;
    }
    return null;
  }

  testWidgets('the play button anchors focus when the player opens', (
    tester,
  ) async {
    // `AmberPlayButton`'s `autofocus` was inert before this wave: the screen
    // wrapped everything in a `Focus(autofocus: true)` whose rect was the
    // whole screen, and `_Autofocus.applyIfValid` needs
    // `scope.focusedChild == null` (focus_manager.dart:159-163). The player's
    // own scope is what makes the request valid again.
    await pumpPlayer(tester);
    expect(FocusManager.instance.primaryFocus?.hasPrimaryFocus, isTrue);
    expect(focusedTooltip(tester), isNull, reason: 'the play button has none');

    // It is the middle of the transport bar, so left and right both work.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(focusedTooltip(tester), 'Avanzar 10 s (→)');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(focusedTooltip(tester), 'Retroceder 10 s (←)');
  });

  testWidgets('every player control is reachable with the D-pad', (
    tester,
  ) async {
    // The regression this whole wave exists for: the track menu, the cast
    // button, fullscreen and close could never receive focus, because the
    // screen's own key handler consumed left and right for seeking and
    // nothing satisfied the vertical traversal predicate.
    final scope = await pumpPlayer(tester);

    final reached = <String>{};
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowLeft,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      final tooltip = focusedTooltip(tester);
      if (tooltip != null) reached.add(tooltip);
      // Focus must never escape into the shell behind the video.
      expect(
        FocusManager.instance.primaryFocus?.ancestors.contains(scope),
        isTrue,
        reason: 'focus left the player scope after ${key.debugName}',
      );
    }

    expect(
      reached,
      containsAll(<String>[
        'Enviar a la TV',
        'Audio y subtítulos',
        'Pantalla completa (F)',
        'Volver',
      ]),
    );
  });

  testWidgets('a hidden chrome parks focus on the scope, not on a control', (
    tester,
  ) async {
    // `IgnorePointer` only stops pointers. Without `ExcludeFocus` the D-pad
    // would move focus onto invisible buttons with no highlight on screen —
    // and the scope has to keep the key handler alive when it does, or the
    // remote goes dead on a bare video surface.
    final keys = <LogicalKeyboardKey>[];
    final scope = await pumpPlayer(tester, keysSeen: keys);

    // The chrome starts up, with the play button focused; then it auto-hides.
    expect(scope.hasPrimaryFocus, isFalse);
    setChromeVisible(false);
    await tester.pump();

    expect(scope.hasPrimaryFocus, isTrue);
    expect(scope.focusedChild, isNull);

    keys.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(keys, [LogicalKeyboardKey.arrowRight]);
    expect(scope.hasPrimaryFocus, isTrue);

    // And when it comes back, the next directional press finds a real control
    // again even though nothing re-autofocuses.
    setChromeVisible(true);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(focusedTooltip(tester), isNotNull);

    // Which is the state `resolvePlayerKey` reads to keep seeking on the
    // D-pad while the chrome is down.
    expect(
      resolvePlayerKey(
        LogicalKeyboardKey.arrowRight,
        deviceClass: DeviceClass.tv,
        controlsVisible: false,
        chromeHasFocus: !scope.hasPrimaryFocus,
      ).action,
      PlayerAction.forward,
    );
  });

  testWidgets('desktop leaves the chrome unfocused', (tester) async {
    // Desktop and mobile drive the player from the keyboard alone; a focus
    // ring appearing on the play button would be a visible regression there.
    final scope = await pumpPlayer(tester, deviceClass: DeviceClass.desktop);

    // Focus is parked on the player's own scope, exactly where the old
    // full-screen `Focus` used to hold it, so every key still reaches `_onKey`.
    expect(scope.hasPrimaryFocus, isTrue);
    expect(scope.focusedChild, isNull);
    expect(focusedTooltip(tester), isNull);
  });
}
