import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/presentation/widgets/media_cards.dart';

void main() {
  testWidgets('a poster card is reachable and activatable with a D-pad', (
    tester,
  ) async {
    final taps = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Row(
              children: [
                for (final title in ['Uno', 'Dos'])
                  PosterCard(
                    title: title,
                    meta: '2024',
                    artworkUrl: null,
                    onTap: () => taps.add(title),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Reach the first card, then the second, then activate it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();

    expect(taps, ['Dos']);
  });
}
