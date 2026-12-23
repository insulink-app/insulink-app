import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/ai_chat/ai_chat_request.dart';
import 'package:insulink/src/ai_chat/ai_chat_sources.dart';
import 'package:insulink/src/ai_chat/ai_glucose_trace.dart';
import 'package:insulink/src/google_health/google_health_models.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/profile/basal/basal_profile.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/factor_schedule.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_shimmer_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_sparkle.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_request.dart';
import 'package:insulink/src/profile/tuning/ai/ai_thinking.dart';
import 'package:insulink/src/profile/tuning/tuning_sources.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

import '../support/secure_storage_mock.dart';

/// The chat's body comes off a background isolate unchanged, and the light on
/// the waiting trace runs, or rests when the system asks for no animation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 5, 11);
  final archive = SplayTreeMap<int, int>.fromIterable(
    List.generate(
      2 * 24 * 12,
      (step) =>
          now.subtract(Duration(minutes: step * 5)).millisecondsSinceEpoch ~/
          Duration.millisecondsPerMinute,
    ),
    value: (minute) => 100 + (minute as int) % 60,
  );
  final meals = [
    Meal(
      time: now.subtract(const Duration(hours: 5)),
      carbs: 50,
      glucoseMgdl: 140,
      bolus: 5,
      entries: const [],
    ),
  ];

  test('the isolate builds the same body', () async {
    installSecureStorageMock();
    final request = AiChatRequest(
      messages: const [(fromUser: true, text: 'How was my night?')],
      sources: AiChatSources(
        archive: archive,
        meals: meals,
        activityDays: const [],
        workouts: const [],
        healthDays: const [
          GoogleHealthDay(dateKey: '2026-05-10', sleepMinutes: 420),
        ],
        weights: const [],
        hba1c: const [],
        now: now,
      ),
      therapy: AiSuggestionRequest(
        sources: TuningSources(
          archive: archive,
          meals: meals,
          automationExcessAt: (_) => 0,
          now: now,
        ),
        bolus: ProfileBolusState(
          correctionSchedule: FactorSchedule.flat(35),
          carbSchedule: FactorSchedule.flat(12),
          maxBolus: 10,
          insulinDurationH: 4,
        ),
        basal: ProfileBasalState([BasalProfile.initial('Standard')], 0),
        glucose: await ProfileGlucoseState.load(),
        locale: 'en',
      ).detached(),
    );
    final body = await request.body();
    expect(jsonEncode(body), jsonEncode(request.toJson()));
    expect(body['locale'], 'en');
    expect((body['data']! as Map)['therapy'], isNot(contains('locale')));
  });

  Future<void> pumpTrace(WidgetTester tester, {required bool still}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: MaterialApp(
            theme: ThemeData(extensions: const [InsulinkColors.light]),
            home: AiGlucoseTrace(readings: archive),
          ),
        ),
      );

  testWidgets('the light runs along the trace', (tester) async {
    await pumpTrace(tester, still: false);
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no animation leaves a still trace', (tester) async {
    await pumpTrace(tester, still: true);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the status line starts right after the sparkle', (tester) async {
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: Locales.delegates,
        theme: ThemeData(extensions: const [InsulinkColors.light]),
        home: Scaffold(body: AiThinking(onCancel: () {})),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      tester.getTopLeft(find.byType(AiShimmerText)).dx,
      tester.getTopRight(find.byType(AiSparkle)).dx + 10,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
