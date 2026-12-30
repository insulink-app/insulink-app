import 'package:flutter_test/flutter_test.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/photo_revision.dart';
import 'package:insulink/src/injection/photo_revisions.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';

import '../support/secure_storage_mock.dart';

/// A revised earlier meal reaches the dose only with what has not arrived yet,
/// only when the user counts it in, and only for a meal the phone's own log
/// holds (`docs/PHOTO_REVISION.md`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(installSecureStorageMock);

  final now = DateTime(2026, 12, 30, 13);
  final eaten = now.subtract(const Duration(minutes: 30));

  Meal toast({double carbs = 48}) => Meal(
    time: eaten,
    carbs: carbs,
    glucoseMgdl: 110,
    bolus: 4,
    entries: const [],
  );

  PhotoRevision revision({double logged = 48, double carbs = 68}) =>
      PhotoRevision(
        mealKey: toast().logKey,
        name: 'Toast',
        loggedCarbs: logged,
        carbs: carbs,
        reason: 'The pack reads 34 g a slice.',
      );

  PhotoEstimate estimateWith(List<PhotoRevision> revisions) => PhotoEstimate(
    name: 'Soup',
    grams: 300,
    carbs: 20,
    items: const [],
    revisions: revisions,
  );

  test('only the carbs that have not arrived yet count', () {
    expect(revision().pendingCarbs(now: now), 15);
    expect(revision().pendingCarbs(now: eaten), 20);
    expect(
      revision().pendingCarbs(now: eaten.add(const Duration(hours: 2))),
      0,
    );
  });

  test('a meal that had less than logged takes carbs off', () {
    expect(revision(carbs: 28).pendingCarbs(now: now), -15);
  });

  test('the reply is read, an entry without its meal is left out', () {
    final read = PhotoRevision.listFromJson([
      {
        'photo_id': 'abc',
        'time': toast().logKey,
        'name': 'Toast',
        'logged_carbs': 48,
        'carbs': 68,
        'reason': 'The pack reads 34 g a slice.',
      },
      {'name': 'No meal', 'carbs': 10},
    ]);

    expect(read, hasLength(1));
    expect(read.single.mealTime, eaten);
    expect(read.single.loggedCarbs, 48);
    expect(read.single.carbs, 68);
    expect(PhotoRevision.listFromJson(null), isEmpty);
  });

  test('a revision goes by what the phone logged, not by the server', () {
    final placed = revision().against([toast(carbs: 60)]);

    expect(placed!.loggedCarbs, 60);
    expect(placed.pendingCarbs(now: now), 6);
    expect(revision().against(const []), isNull);
  });

  test('nothing reaches the dose until the user counts it in', () {
    final revisions = PhotoRevisions.of(estimateWith([revision()]), [toast()]);

    expect(revisions.shown(now: now), hasLength(1));
    expect(revisions.carbs(now: now), 0);

    revisions.count(revisions.all.single, counted: true);
    expect(revisions.carbs(now: now), 15);

    revisions.count(revisions.all.single, counted: false);
    expect(revisions.carbs(now: now), 0);
  });

  test('the report names every revision, left out or unplaced too', () {
    final unplaced = PhotoRevision(
      mealKey: 1,
      name: 'Gone',
      loggedCarbs: 10,
      carbs: 30,
    );
    final revisions = PhotoRevisions.of(
      estimateWith([revision(), unplaced]),
      [toast(carbs: 50)],
    );

    expect(revisions.report(now: now), [
      {
        'meal': toast().logKey,
        'logged_carbs': 50.0,
        'carbs': 68.0,
        'pending_carbs': 14,
        'counted': false,
      },
      {'meal': 1, 'carbs': 30.0, 'placed': false},
    ]);
    expect(PhotoRevisions.none().report(), isEmpty);
  });

  test('a meal that has all arrived is no longer offered', () {
    final revisions = PhotoRevisions.of(estimateWith([revision()]), [toast()]);

    expect(revisions.shown(now: eaten.add(const Duration(hours: 3))), isEmpty);
  });

  test('confirming corrects only the counted meal in the log', () async {
    final log = await MealState.load();
    await log.addMeal(toast());
    final revisions = PhotoRevisions.of(estimateWith([revision()]), log.meals);

    await revisions.correct(log);
    expect(log.meals.single.carbs, 48);

    revisions.count(revisions.all.single, counted: true);
    await revisions.correct(log);
    expect(log.meals.single.carbs, 68);
    expect(log.meals.single.bolus, 4);
  });
}
