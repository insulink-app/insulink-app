import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/injection_split_bolus.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/injection/split_suggestion.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/notifications/notification_threshold.dart';
import 'package:insulink/src/theme/app_theme.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The split suggestion: when it applies, what it starts with, and that its note
/// only shows where a split is possible.
void main() {
  const suggestion = SplitSuggestion(
    suggests: true,
    switchesOn: true,
    fatLimit: 30,
    split: SplitBolusChoice(enabled: true),
  );

  test('a meal suits a split from the fat limit, never by its carbs', () {
    expect(suggestion.suits(fat: 29), isFalse);
    expect(suggestion.suits(fat: 30), isTrue);
    expect(suggestion.choiceFor(fat: 0), isNull);
    expect(
      SplitSuggestion.thresholds,
      isNot(
        contains(
          isA<NotificationThreshold>().having(
            (one) => one.storageKey,
            'key',
            contains('carbs'),
          ),
        ),
      ),
    );
  });

  test('it suggests but never switches on until chosen', () async {
    final backing = installSecureStorageMock();
    final fresh = await SplitSuggestion.load();
    expect((fresh.suggests, fresh.switchesOn), (true, false));
    backing[SplitSuggestion.enabled.storageKey] = 'false';
    final off = await SplitSuggestion.load();
    expect(off.suits(fat: 100), isFalse);
  });

  test('every share and duration it can be set to has its own button', () {
    void offers(NotificationThreshold setting, List<int> options) {
      for (
        var value = setting.min;
        value <= setting.max;
        value += setting.step
      ) {
        expect(options, contains(value));
      }
    }

    offers(SplitSuggestion.nowPercent, SplitBolusChoice.nowPercents);
    offers(SplitSuggestion.overMinutes, SplitBolusChoice.overMinuteOptions);
  });

  for (final available in [true, false]) {
    testWidgets('the note with a split possible: $available', (tester) async {
      installSecureStorageMock();
      await Locales.init(['de', 'en']);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: Locales.delegates,
          supportedLocales: Locales.supportedLocales,
          home: Scaffold(
            body: InjectionSplitBolus(
              available: available,
              choice: suggestion.split,
              bolus: 8,
              hintKey: 'injection.split.slow_meal_automatic',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await settleLocalized(tester);
      expect(
        find.textContaining('switched on automatically'),
        available ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('4,00 U now, 4,00 U spread over 60 min'),
        available ? findsOneWidget : findsNothing,
      );
    });
  }
}
