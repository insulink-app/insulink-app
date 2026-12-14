import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/basal/basal_profile.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_hint_row.dart';
import 'package:insulink/src/profile/tuning/ai/ai_setting_header.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_reply.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_result.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_tile.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';

/// The answer splits what can be taken over from what cannot: one panel per
/// setting with a button for every suggestion, quiet notes for the rest.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AiSuggestion suggestion(
    String setting,
    String? block,
    String current,
    String proposed,
  ) => AiSuggestion(
    setting: setting,
    block: block,
    current: current,
    proposed: proposed,
    reason: '$setting $block',
  );

  testWidgets('one panel per setting, a button each, notes apart', (
    tester,
  ) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    final reply = AiSuggestionReply(
      summary: 'Summary',
      suggestions: [
        suggestion('basal', 'night', '1', '1.1'),
        suggestion('basal', 'evening', '1', '0.9'),
        suggestion('carb_ratio', 'morning', '12', '11'),
        suggestion('target', null, '', ''),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ProfileBasalState([BasalProfile.initial('S')], 0),
          ),
          ChangeNotifierProvider(
            create: (_) => ProfileBolusState(
              correctionSchedule: FactorSchedule.flat(35),
              carbSchedule: FactorSchedule.flat(12),
              maxBolus: 10,
              insulinDurationH: 4,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: Locales.delegates,
          supportedLocales: Locales.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AiSuggestionResult(outcome: (reply: reply, failure: null)),
            ),
          ),
        ),
      ),
    );
    await settleLocalized(tester);
    expect(find.byType(AiSettingHeader), findsNWidgets(2));
    expect(find.byType(AiSuggestionTile), findsNWidgets(3));
    expect(find.text('Adopt'), findsNWidgets(3));
    expect(find.byType(AiHintRow), findsOneWidget);
  });
}
