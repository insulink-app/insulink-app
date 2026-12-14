import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/profile/tuning/ai/ai_reveal_text.dart';

/// A fresh answer is written out word by word and ends complete, or appears
/// at once when the system asks for no animation.
void main() {
  const answer = 'Your nights were stable this week.';

  String shownText(WidgetTester tester) =>
      tester.widget<SelectableText>(find.byType(SelectableText)).data!;

  testWidgets('the answer is written out and ends complete', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AiRevealText(text: answer)),
    );
    await tester.pump(const Duration(milliseconds: 60));
    expect(answer.startsWith(shownText(tester)), isTrue);
    expect(shownText(tester).length, lessThan(answer.length));
    await tester.pumpAndSettle();
    expect(shownText(tester), answer);
  });

  testWidgets('no animation shows the whole answer at once', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: AiRevealText(text: answer)),
      ),
    );
    expect(shownText(tester), answer);
  });
}
