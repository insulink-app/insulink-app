import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/pump/loop/loop_decision.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:insulink/src/theme/app_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../support/locale_pump.dart';
import '../support/secure_storage_mock.dart';
import 'package:insulink/src/pump/loop/loop_journal_copy_button.dart';

/// The copied text is what gets analysed after an incident, so it has to carry
/// every cycle with the inputs it was decided on, in the order the page shows.
void main() {
  final newest = PodLoopCycle(
    at: DateTime(2026, 12, 18, 21, 5),
    unitsPerHour: 0.25,
    scheduledUnitsPerHour: 0.25,
    reason: LoopReason.correcting,
    delivered: true,
    boundBy: LoopBound.maxIob,
    mgdl: 224,
    trendPerMinute: 3.5,
    iobUnits: 3.4,
  );
  final older = PodLoopCycle(
    at: DateTime(2026, 12, 18, 21),
    unitsPerHour: 0,
    scheduledUnitsPerHour: 0.25,
    reason: LoopReason.correcting,
    delivered: false,
  );

  test('every cycle is copied with its inputs, newest first', () {
    final copied =
        jsonDecode(LoopJournalCopyButton.textOf([newest, older])) as List;

    expect(copied, hasLength(2));
    expect(copied.first, newest.toJson());
    expect(copied.first['mgdl'], 224);
    expect(copied.first['bound'], 'maxIob');
    expect(copied.last['sent'], isFalse);
  });

  test('the copied text reads back as the same cycles', () {
    final copied =
        jsonDecode(LoopJournalCopyButton.textOf([newest, older])) as List;
    final read = PodLoopCycle.fromJson(copied.first as Map<String, dynamic>);

    expect(read.at, newest.at);
    expect(read.iobUnits, 3.4);
    expect(read.boundBy, LoopBound.maxIob);
  });

  test('an empty journal copies as an empty list', () {
    expect(LoopJournalCopyButton.textOf(const []), '[]');
  });

  Future<List<String>> showButton(
    WidgetTester tester,
    List<PodLoopCycle> cycles,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    installSecureStorageMock();
    await Locales.init(['de', 'en']);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: Locales.delegates,
        supportedLocales: Locales.supportedLocales,
        home: Scaffold(
          appBar: AppBar(actions: [LoopJournalCopyButton(cycles: cycles)]),
        ),
      ),
    );
    await settleLocalized(tester);
    return copied;
  }

  testWidgets('a tap copies the journal and nods with a check, then reverts', (
    tester,
  ) async {
    final copied = await showButton(tester, [newest, older]);

    await tester.tap(find.byType(LoopJournalCopyButton));
    await tester.pump();

    expect(copied.single, LoopJournalCopyButton.textOf([newest, older]));
    expect(find.byIcon(PhosphorIconsBold.check), findsOneWidget);
    expect(find.byTooltip('Copied'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));

    expect(find.byIcon(PhosphorIconsBold.copy), findsOneWidget);
  });

  testWidgets('an empty journal offers nothing to copy', (tester) async {
    final copied = await showButton(tester, const []);

    await tester.tap(find.byType(LoopJournalCopyButton));
    await tester.pump();

    expect(copied, isEmpty);
    expect(find.byIcon(PhosphorIconsBold.copy), findsOneWidget);
  });
}
