import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/core/widgets/focusable.dart';
import 'package:free_iptv_player/core/widgets/hover_scale.dart';

void main() {
  /// Two focusables side by side, each reporting its own active state.
  Future<List<bool>> pumpPair(WidgetTester tester, List<int> taps) async {
    final active = [false, false];
    await tester.pumpWidget(
      MaterialApp(
        home: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Row(
            children: [
              for (var i = 0; i < 2; i++)
                Focusable(
                  autofocus: i == 0,
                  onTap: () => taps.add(i),
                  builder: (context, state) {
                    active[i] = state.active;
                    return SizedBox(width: 100, height: 100, key: ValueKey(i));
                  },
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return active;
  }

  testWidgets('takes focus and reports it as active', (tester) async {
    final active = await pumpPair(tester, []);

    expect(active[0], isTrue, reason: 'the autofocused item is active');
    expect(active[1], isFalse);
  });

  testWidgets('a right arrow moves focus to the next item', (tester) async {
    final active = await pumpPair(tester, []);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(active[0], isFalse);
    expect(active[1], isTrue);
  });

  testWidgets('Enter activates the focused item', (tester) async {
    final taps = <int>[];
    await pumpPair(tester, taps);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(taps, [0]);
  });

  testWidgets('the D-pad centre activates the focused item', (tester) async {
    // Android TV and Fire TV remotes send `select`, not `enter`.
    final taps = <int>[];
    await pumpPair(tester, taps);

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, [0]);
  });

  testWidgets('a tap works and moves focus onto what was tapped', (
    tester,
  ) async {
    final taps = <int>[];
    final active = await pumpPair(tester, taps);

    await tester.tap(find.byKey(const ValueKey(1)));
    await tester.pump();

    expect(taps, [1]);
    expect(active[1], isTrue, reason: 'focus follows the tap');
    expect(active[0], isFalse);
  });

  testWidgets('a disabled focusable does not fire', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Focusable(
          enabled: false,
          onTap: () => taps.add(0),
          builder: (context, state) =>
              const SizedBox(width: 100, height: 100, key: ValueKey(0)),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey(0)));
    await tester.pump();

    expect(taps, isEmpty);
  });

  testWidgets('HoverScale grows when it receives focus', (tester) async {
    // HoverScale's own Focus node is observe-only (canRequestFocus: false),
    // matching production: HoverScale wraps a real focus stop — a Focusable
    // card, a button — and merely reacts when focus lands somewhere inside
    // it. So the child here must itself be focusable, exactly like a real
    // Focusable descendant would be.
    await tester.pumpWidget(
      MaterialApp(
        home: HoverScale(
          child: Focus(
            autofocus: true,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scale.scale, greaterThan(1.0), reason: 'focus lifts the card');
  });
}
