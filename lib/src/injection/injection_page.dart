import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/activity_mode/recovery_bolus.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/injection/carbs_on_board.dart';
import 'package:insulink/src/injection/photo_carbs.dart';
import 'package:insulink/src/injection/photo_carbs_notice.dart';
import 'package:insulink/src/ai/ai_decision_report.dart';
import 'package:insulink/src/injection/photo_absorption_note.dart';
import 'package:insulink/src/injection/photo_decision.dart';
import 'package:insulink/src/injection/photo_estimate.dart';
import 'package:insulink/src/injection/photo_estimate_item.dart';
import 'package:insulink/src/injection/photo_revision.dart';
import 'package:insulink/src/injection/photo_revision_note.dart';
import 'package:insulink/src/injection/photo_revisions.dart';
import 'package:insulink/src/nutrition/meal/meal_entry_nutrients_sheet.dart';
import 'package:insulink/src/injection/insulin_on_board.dart';
import 'package:insulink/src/injection/bolus_delivery.dart';
import 'package:insulink/src/injection/bolus_dispatcher.dart';
import 'package:insulink/src/injection/injection_confirm_button.dart';
import 'package:insulink/src/injection/meal_camera_page.dart';
import 'package:insulink/src/injection/pending_meal_bolus.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_prompt.dart';
import 'package:insulink/src/injection/eat_timer/eat_timer_start.dart';
import 'package:insulink/src/injection/eat_timer/eat_wait_preview.dart';
import 'package:insulink/src/injection/pre_bolus/open_pre_bolus.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_mark.dart';
import 'package:insulink/src/injection/pre_bolus/pre_bolus_mark_switch.dart';
import 'package:insulink/src/injection/photo_meal_leave_guard.dart';
import 'package:insulink/src/injection/injection_products_tab.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/nutrition/meal/meal.dart';
import 'package:insulink/src/nutrition/meal/meal_nutrients_strip.dart';
import 'package:insulink/src/nutrition/meal/meal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/pump/loop/loop_glucose.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:provider/provider.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:insulink/src/injection/injection_sheet_parts.dart';
import 'package:insulink/src/injection/injection_split_bolus.dart';
import 'package:insulink/src/injection/meal_memory/meal_memory_note.dart';
import 'package:insulink/src/injection/running_bolus_follow_prompt.dart';
import 'package:insulink/src/injection/sitting_low_charge.dart';
import 'package:insulink/src/injection/split_bolus_choice.dart';
import 'package:insulink/src/injection/split_suggestion.dart';
import 'package:insulink/src/sport/sport_format.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Starts the bolus flow on the meal camera; the photo, or the manual choice,
/// replaces it with [InjectionPage].
Future<void> startInjection(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          MealCameraPage(next: (estimate) => InjectionPage(estimate: estimate)),
    ),
  );
}

/// Calculator and confirmation on one page: carbs (a manual amount PLUS the
/// ones summed from picked products) + current glucose → the suggested,
/// still-editable bolus, confirmed right here. Glucose is handled in mg/dL
/// throughout to match the configured factors.
///
/// Opened with the camera's [estimate], the carbs are already filled in; opened
/// without one, the carbs field takes the focus for typing.
class InjectionPage extends StatefulWidget {
  const InjectionPage({super.key, this.estimate});

  final PhotoEstimate? estimate;

  @override
  State<InjectionPage> createState() => _InjectionPageState();
}

class _InjectionPageState extends State<InjectionPage> {
  final _carbsController = TextEditingController();
  final _bolusController = TextEditingController();
  late final TextEditingController _glucoseController;

  /// Products picked from the food database; their carbs add to the manual
  /// [_carbsController] amount.
  List<MealEntry> _productEntries = const [];

  /// The last photo estimate. It stays when the user types over the carbs
  /// field: a corrected total is still that plate, so its foods and its photo
  /// stay on the meal. Only another photo replaces it.
  PhotoEstimate? _photoEstimate;

  /// The earlier meals that photo's estimate revised, and which of them the
  /// user counts into this bolus (`docs/PHOTO_REVISION.md`).
  PhotoRevisions _revisions = PhotoRevisions.none();

  /// When that photo came in, while its meal still waits for a bolus. Null
  /// without a photo and from the moment a bolus is confirmed here.
  DateTime? _photoTakenAt;

  late final MealState _mealLog;

  /// What the meal is logged with: the photo's foods and the picked products,
  /// so protein reaches the day's totals either way.
  List<MealEntry> get _mealEntries => [
    ...?_photoEstimate?.entries(),
    ..._productEntries,
  ];

  /// Once the user types in the bolus field we stop overwriting it with the
  /// suggestion; [_settingBolus] guards our own programmatic writes.
  bool _bolusEdited = false;

  /// How the user set the split themselves, which then stands for this bolus;
  /// null while they have not touched it. Only offered with a pod.
  SplitBolusChoice? _ownSplit;

  /// Null until read from the settings; nothing is suggested before that.
  SplitSuggestion? _splitSuggestion;
  bool _settingBolus = false;

  /// The cut after a long endurance bout, read once when the sheet opens.
  RecoveryBolus _recoveryBolus = const RecoveryBolus.none();
  OpenPreBolus? _openPreBolus;

  /// Whether the user chose to give this carb-free dose as a pre-bolus.
  bool _asPreBolus = false;

  @override
  void initState() {
    super.initState();
    final current = context.read<CgmController>().currentMgdl;
    _glucoseController = TextEditingController(
      text: current != null ? '$current' : '',
    );
    if (widget.estimate case final estimate?) {
      _takeEstimate(estimate);
    }
    _carbsController.addListener(_recompute);
    _glucoseController.addListener(_recompute);
    _bolusController.addListener(_onBolusEdited);
    _mealLog = context.read<MealState>()
      ..addListener(_leaveIfDeliveredElsewhere)
      ..addListener(_loadPreBolus);
    // Prefill the suggestion from the prefilled glucose (listeners don't fire for
    // the initial text); after the first frame so setState is legal.
    WidgetsBinding.instance.addPostFrameCallback((_) => _recompute());
    _refreshPumpInsulin();
    _loadRecoveryBolus();
    _loadPreBolus();
    _loadSplitSuggestion();
  }

  Future<void> _loadSplitSuggestion() async {
    final suggestion = await SplitSuggestion.load();
    if (mounted) {
      setState(() => _splitSuggestion = suggestion);
    }
  }

  /// Reads the pre-bolus waiting for this meal, which the service isolate
  /// wrote when the offer was accepted (`docs/PRE_BOLUS.md`). Read again when
  /// the meal log changes, for one delivered while this sheet is open.
  Future<void> _loadPreBolus() async {
    final open = await const OpenPreBolusStore().load();
    if (mounted) {
      _openPreBolus = open;
      _recompute();
    }
  }

  /// Reads the recovery cut, which is kept in storage by the service isolate's
  /// activity mode, and recomputes the suggestion with it.
  Future<void> _loadRecoveryBolus() async {
    final recovery = await RecoveryBolus.load(DateTime.now());
    if (mounted) {
      _recoveryBolus = recovery;
      _recompute();
    }
  }

  /// Re-reads the pod store before anything is suggested from it.
  ///
  /// The automation runs in the background SERVICE isolate and the store serves
  /// its getters from a cache that is per isolate. Without this the calculator
  /// would subtract whatever automated insulin this isolate happened to know
  /// about when the app started, which for a sheet opened hours later is none.
  Future<void> _refreshPumpInsulin() async {
    await context.read<PodController>().store.reload();
    if (mounted) {
      _recompute();
    }
  }

  @override
  void dispose() {
    _mealLog
      ..removeListener(_leaveIfDeliveredElsewhere)
      ..removeListener(_loadPreBolus);
    _carbsController.dispose();
    _glucoseController.dispose();
    _bolusController.dispose();
    super.dispose();
  }

  /// Closes the page once the notification's button delivered this meal. The
  /// page can outlive that in the background, and its button would then deliver
  /// the same dose again. Removes this route rather than popping, because the
  /// camera may be open on top of it.
  void _leaveIfDeliveredElsewhere() {
    final takenAt = _photoTakenAt;
    if (takenAt == null || !mounted) {
      return;
    }
    final delivered = _mealLog.meals.any(
      (meal) => meal.time.isAfter(takenAt) && meal.carbs > 0 && meal.bolus > 0,
    );
    if (delivered) {
      _photoTakenAt = null;
      Navigator.of(context).removeRoute(ModalRoute.of(context)!);
    }
  }

  void _onBolusEdited() {
    if (_settingBolus) {
      return;
    }
    _bolusEdited = true;
    setState(() {});
  }

  double get _manualCarbs =>
      double.tryParse(_carbsController.text.replaceAll(',', '.')) ?? 0;

  double get _productCarbs =>
      _productEntries.fold(0, (sum, entry) => sum + entry.carbs);

  double get _carbs => _manualCarbs + _productCarbs;

  /// The carbs the dose is sized for: this meal's, plus what is still to
  /// arrive of an earlier meal the user counted in ([PhotoRevisions.carbs],
  /// negative when that meal had less than logged). Never below zero. The meal
  /// itself is still logged with [_carbs] alone.
  double get _dosedCarbs =>
      (_carbs + _revisions.carbs()).clamp(0, double.infinity).toDouble();

  int? get _glucose => int.tryParse(_glucoseController.text);

  /// Everything still working, not just the user's own doses.
  ///
  /// It used to be the meal log alone. While the automation runs an elevated
  /// temporary basal, the insulin it has added is real and was invisible here, so
  /// the suggestion carried a full correction on top of it. That is the stacking
  /// hypo this calculator exists to prevent, arriving through the one door it was
  /// not watching. [InsulinOnBoard] is now the single answer both the calculator
  /// and the automation ask.
  ///
  /// Deliberately `read`, not `watch`: [_suggested] reaches this from the field
  /// listeners, which run OUTSIDE build, where watch throws. Nothing is lost —
  /// this sheet is the only way to log a dose, so the meal log cannot change
  /// while it is open.
  InsulinOnBoardParts get _onBoard {
    final duration = context.read<ProfileBolusState>().insulinDuration;
    return InsulinOnBoard(duration).parts(
      context.read<MealState>().meals,
      pod: context.read<PodController>().store,
    );
  }

  double get _activeInsulin => _onBoard.total;

  /// The waiting pre-bolus as credit for the carbs on this sheet. A dose with
  /// no carbs is a correction and takes none: the pre-bolus stays for its meal.
  PreBolusCredit get _preBolus => PreBolusCredit(
    _carbs > 0
        ? _openPreBolus?.waitingEntry(context.read<MealState>().meals)
        : null,
    context.read<ProfileBolusState>().insulinDuration,
  );

  /// Whether this dose could be kept as a pre-bolus for the next meal.
  PreBolusMark get _preBolusMark => PreBolusMark(
    carbs: _carbs,
    units: _bolus ?? 0,
    split: _effectiveSplit.enabled,
    open: _openPreBolus,
    meals: context.read<MealState>().meals,
  );

  /// The mark as it stands: only while the switch is on screen.
  PreBolusMark? get _chosenPreBolusMark {
    final mark = _preBolusMark;
    return _asPreBolus && mark.allowed ? mark : null;
  }

  /// Bolus units the pod actually put out within the past hour.
  ///
  /// What the delivery guard's rolling ceiling is about, and NOT the same as
  /// insulin on board: on board reaches back a whole insulin duration and now
  /// also carries what the automation added, so using it here would refuse a
  /// legitimate meal bolus because of basal given two hours ago.
  double get _deliveredLastHour => context
      .read<PodController>()
      .store
      .bolusUnitsWithin(const Duration(hours: 1));

  /// Suggested bolus in units, or null while glucose is empty/invalid. Cut by
  /// [_recoveryBolus] after a long endurance bout.
  double? get _suggested {
    final glucose = _glucose;
    if (glucose == null) {
      return null;
    }
    final bolus = context.read<ProfileBolusState>();
    final glucoseState = context.read<ProfileGlucoseState>();
    final meals = context.read<MealState>().meals;
    final cobGrams = const CarbsOnBoard().grams(meals);
    final lowCharged = SittingLowCharge(
      bolus,
      targetMgdl: glucoseState.targetMid,
    ).units(meals, DateTime.now());
    final suggestion = _preBolus.suggestion(
      (iobUnits) => bolus.suggestedBolus(
        carbs: _dosedCarbs,
        glucoseMgdl: glucose,
        targetMgdl: glucoseState.targetMid,
        iobUnits: iobUnits,
        cobGrams: cobGrams,
        lowChargedUnits: lowCharged,
      ),
      _activeInsulin,
    );
    return _recoveryBolus.reduce(suggestion);
  }

  double? get _bolus =>
      double.tryParse(_bolusController.text.replaceAll(',', '.'));

  int get _maxBolus => context.read<ProfileBolusState>().maxBolus;

  /// Whether the entered bolus is above the user's configured maximum. The
  /// suggestion is deliberately NOT capped to it: silently rewriting the number
  /// would hide the conflict, so an over-max value blocks the sheet instead and
  /// the user lowers it themselves.
  bool get _exceedsMax => (_bolus ?? 0) > _maxBolus;

  /// Recompute the suggestion; overwrite the bolus field only while the user
  /// hasn't edited it themselves.
  void _recompute() {
    if (!_bolusEdited) {
      _settingBolus = true;
      _bolusController.text = _suggested == null
          ? ''
          : sportDecimal(_suggested!, 1);
      _settingBolus = false;
    }
    _rememberPhotoMeal();
    setState(() {});
  }

  /// Hands the calculator's current state to the service, which warns if no
  /// bolus follows. Rewritten on every change, so the warning offers what the
  /// page shows now rather than what the photo first estimated.
  void _rememberPhotoMeal() {
    final takenAt = _photoTakenAt;
    if (takenAt == null) {
      return;
    }
    final pending = PendingMealBolus(
      takenAt: takenAt,
      meal: Meal(
        time: takenAt,
        carbs: _carbs,
        glucoseMgdl: _glucose ?? 0,
        bolus: _warningBolus,
        entries: _mealEntries,
      ),
    );
    unawaited(const PendingMealBolusStore().save(pending));
  }

  /// The dose the missed-meal warning may offer from its button. None while a
  /// revised earlier meal is counted in: that share shrinks by the minute and
  /// belongs to a dose the user confirms on this page, not to one given from a
  /// notification that names only this meal's carbs.
  double get _warningBolus =>
      _revisions.carbs() == 0 ? (_confirmableBolus ?? 0) : 0;

  void _onProductItems(List<MealEntry> items) {
    _productEntries = items;
    _recompute();
  }

  /// How the confirmed bolus reaches the body: through a paired pod when there is
  /// one, otherwise only into the log, exactly as before pump support existed.
  ///
  /// The pod's own limits sit underneath, but the ceilings passed here are the
  /// user's own [ProfileBolusState] settings, so the number the sheet already
  /// enforces is the number the pump enforces too.
  BolusDelivery get _delivery => _deliveryThat(followsRunningBolus: false);

  BolusDelivery _deliveryThat({required bool followsRunningBolus}) {
    final bolusSettings = context.read<ProfileBolusState>();
    return BolusDelivery(
      controller: context.read<PodController>(),
      maxBolusUnits: bolusSettings.maxBolus.toDouble(),
      maxUnitsPerHour: bolusSettings.maxBolus.toDouble(),
      followsRunningBolus: followsRunningBolus,
    );
  }

  /// The bolus the confirm button may hand on: null while glucose is missing
  /// or the bolus is invalid or above the maximum, which disables it.
  double? get _confirmableBolus =>
      _glucose == null || _exceedsMax ? null : _bolus;

  /// Whether a confirmation is being worked through. A second one started on
  /// top of it logged the meal again and popped the navigator again, which took
  /// the root route with it and left a black screen.
  bool _confirming = false;

  /// Logs the confirmed meal, hands a pump dose to the dispatcher and closes,
  /// once: a call while one is still running does nothing.
  ///
  /// A handed over dose is not delivered yet: the dispatcher carries it from
  /// here and writes the insulin onto this exact meal once the pod names it.
  ///
  /// While a manual bolus still runs the user is asked first whether this one
  /// should follow it (`RunningBolusFollowPrompt`); a no leaves the page as it
  /// is, with nothing logged.
  ///
  /// Dose and split are taken before anything is awaited: logging the meal
  /// recomputes the page, and an automatic split that went away with it would
  /// send the whole dose at once.
  ///
  /// An earlier meal the user counted in is corrected in the log right after
  /// this one is written ([PhotoRevisions.correct]), so the log then holds what
  /// this dose was sized for.
  ///
  /// A dose logged by hand starts the eat timer only after the page closed, so
  /// the prompt the timer raises is not the route that close pops. A meal
  /// logged without insulin runs it too, for the event log's sake: it says
  /// that this meal had no wait and why.
  Future<void> _confirmed(BolusDeliveryResult outcome) async {
    if (_confirming) {
      return;
    }
    _confirming = true;
    try {
      await _logAndHandOver(outcome);
    } finally {
      _confirming = false;
    }
  }

  Future<void> _logAndHandOver(BolusDeliveryResult outcome) async {
    final bolus = _bolus;
    final glucose = _glucose;
    final split = _effectiveSplit;
    if (bolus == null || glucose == null) {
      return;
    }
    final follows = outcome.isPending
        ? await RunningBolusFollowPrompt(
            context.read<PodController>(),
          ).ask(context)
        : null;
    if (follows == false || !mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    _photoTakenAt = null;
    await const PendingMealBolusStore().clear();
    if (!mounted) {
      return;
    }
    final preBolus = _preBolus;
    final mark = _chosenPreBolusMark;
    unawaited(_photoDecision(split)?.send());
    final log = context.read<MealState>();
    final meal = await _record(log, glucose, outcome, asPreBolus: mark != null);
    await _revisions.correct(log);
    await _claimPreBolus(preBolus, meal);
    final handedOver = outcome.isPending && mounted;
    final afterDelivery = _afterDelivery(
      mark,
      preBolus,
      meal,
      dosed: handedOver || outcome.recordedUnits > 0,
      splits: split.laterUnits(bolus) > 0,
    );
    if (handedOver) {
      await _handOver(
        bolus,
        split,
        meal,
        afterDelivery,
        followsRunningBolus: follows ?? false,
      );
    }
    if (mounted) {
      navigator.pop();
    }
    if (!handedOver) {
      await afterDelivery?.call();
    }
  }

  /// The note for the account's log of AI judgements on what this meal did
  /// with its photo estimate, or null for a meal without one.
  AiDecisionReport? _photoDecision(SplitBolusChoice split) =>
      switch (_photoEstimate) {
        final estimate? => PhotoDecision(
          estimate: estimate,
          carbs: _carbs,
          split: split,
          automatic: _splitAutomatic,
          revisionCarbs: _revisions.carbs(),
          revisions: _revisions.report(),
        ).report,
        null => null,
      };

  /// What runs once the dose is known to be in: for a dose marked as a
  /// pre-bolus the record the next meal takes it off by, otherwise the eat
  /// timer. A meal barred from waiting ([_eatWaitBar]) starts no wait there,
  /// the timer only writes the reason down. A pre-bolus mark is kept for a
  /// dose that went in whole: not without insulin ([dosed]), not as a split
  /// ([splits]).
  Future<void> Function()? _afterDelivery(
    PreBolusMark? mark,
    PreBolusCredit preBolus,
    Meal meal, {
    required bool dosed,
    required bool splits,
  }) {
    if (mark != null) {
      return dosed && !splits ? () => mark.keep(meal) : null;
    }
    final bar = _eatWaitBar(preBolus, dosed: dosed, splits: splits);
    return _eatTimerFor(meal, bar)?.begin;
  }

  /// Why this meal cannot wait before eating whatever its glucose says, as
  /// the event log names it (`eat_wait_skipped`), or null. Without insulin
  /// there is nothing to wait for, a pre-bolus taken off had its head start
  /// already, and a split holds insulin back on purpose.
  String? _eatWaitBar(
    PreBolusCredit preBolus, {
    required bool dosed,
    required bool splits,
  }) {
    if (!dosed) {
      return 'no_dose';
    }
    if (preBolus.entry != null) {
      return 'pre_bolus';
    }
    return splits ? 'split' : null;
  }

  /// The wait before [meal], or only the note that it has none when it is
  /// [barredBy] something. Without the service nobody would end the wait, so
  /// it counts as no usable reading then. Null once the page is gone.
  EatTimerStart? _eatTimerFor(Meal meal, String? barredBy) {
    if (!mounted) {
      return null;
    }
    final controller = context.read<CgmController>();
    return EatTimerStart(
      carbs: meal.carbs,
      fat: meal.fat ?? 0,
      mealKey: meal.logKey,
      barredBy: barredBy,
      prompt: EatTimerPrompt(Navigator.of(context)),
      readGlucose: () => _loopGlucose(controller),
    );
  }

  /// The reading the eat timer sizes its wait from. Without the service
  /// nobody would end the wait, so it counts as no usable reading then.
  LoopGlucose _loopGlucose(CgmController controller) => LoopGlucose.from(
    controller.archiveSince(
      controller.connected ? LoopGlucose.lookback : Duration.zero,
    ),
    now: DateTime.now(),
  );

  /// Whether the eat timer will start after this dose: not after a pre-bolus,
  /// not for a split, not without insulin.
  bool get _eatWaitApplies =>
      _preBolus.entry == null &&
      _chosenPreBolusMark == null &&
      !_effectiveSplit.enabled &&
      (_bolus ?? 0) > 0;

  /// Counts the pre-bolus this sheet took off as part of [meal]'s dose
  /// ([Meal.splitOf]), so the automation sees those carbs covered and the next
  /// sheet does not take it off again.
  Future<void> _claimPreBolus(PreBolusCredit preBolus, Meal meal) async {
    final entry = preBolus.entry;
    final linked = preBolus.linkedTo(meal);
    if (entry == null || linked == null || !mounted) {
      return;
    }
    await context.read<MealState>().updateMeal(entry, linked);
    await const OpenPreBolusStore().clear();
  }

  /// Whether a pump dose is still on its way. The dispatcher takes one at a
  /// time and drops a second without a word, so confirming now would log the
  /// meal as pump-dosed while nothing goes to the pod (and, for a split, start
  /// its later parts without the share meant for now). Watched, so the button
  /// comes back the moment the dose is through.
  bool _pumpBusy(bool usesPump) =>
      usesPump && context.watch<BolusDispatcher>().isSending;

  /// The split suggested for the meal and dose on the page, or null for
  /// none: the photo's own judgement when it has one, else the fat limit.
  SplitBolusChoice? get _suggestedSplit => (_bolus ?? 0) > 0
      ? _splitSuggestion?.choiceFor(
          fat: _draftMeal.fat ?? 0,
          advice: _photoEstimate?.absorption,
        )
      : null;

  bool get _splitSuits => _suggestedSplit != null;

  /// Whether the split is on because of the meal and not by the user. Follows
  /// the meal, so it is off again when the fat falls below the limit.
  bool get _splitAutomatic =>
      _ownSplit == null && _splitSuits && _splitSuggestion!.switchesOn;

  /// The controls start from the suggested shares, so switching the split
  /// on by hand lands on them too; on by itself only when the user chose so.
  SplitBolusChoice get _split =>
      _ownSplit ??
      (_suggestedSplit ?? const SplitBolusChoice()).copyWith(
        enabled: _splitAutomatic,
      );

  /// The note under the switch. A photo's judgement names itself, so the
  /// user knows the shares are the model's and not their settings'.
  String? get _splitHintKey {
    final source = _photoEstimate?.absorption == null
        ? 'slow_meal'
        : 'slow_photo';
    if (_splitAutomatic) {
      return 'injection.split.${source}_automatic';
    }
    return _splitSuits && !_split.enabled ? 'injection.split.$source' : null;
  }

  /// The split as it will be carried out: off whenever the controls are not
  /// on screen, so a switch flipped before a plan appeared (or before the
  /// service went away) cannot start one over it.
  SplitBolusChoice get _effectiveSplit =>
      _splitOffered && _serviceRunning ? _split : const SplitBolusChoice();

  /// Whether the split controls are shown: with a pod, and no plan running.
  bool get _splitOffered => _delivery.usesPump && !_splitRunning;

  /// Only the background service gives the later parts, so without it a split
  /// would promise insulin nobody delivers.
  bool get _serviceRunning => context.read<CgmController>().connected;

  /// Whether a split bolus still has parts to give, so a second one cannot be
  /// started over it. A plan whose parts all lapsed no longer counts.
  bool get _splitRunning =>
      (context.read<PodController>().store.splitBolus?.remainingUnitsAt(
            DateTime.now(),
          ) ??
          0) >
      0;

  /// Plans the later parts of a split dose, then sends what goes out now. The
  /// plan goes first, so the insulin it promises is on board before anything
  /// else can be dosed against it. [onDelivered] runs for a split too: it
  /// knows the meal is one and starts no wait for it.
  Future<void> _handOver(
    double bolus,
    SplitBolusChoice split,
    Meal meal,
    Future<void> Function()? onDelivered, {
    required bool followsRunningBolus,
  }) async {
    final dispatcher = context.read<BolusDispatcher>();
    final delivery = _deliveryThat(followsRunningBolus: followsRunningBolus);
    final deliveredLastHour = _deliveredLastHour;
    final plan = split.plan(bolus, from: DateTime.now(), mealKey: meal.logKey);
    if (plan != null) {
      await delivery.controller.store.saveSplitBolus(plan);
      delivery.controller.notifyRunningBolusChanged();
    }
    final nowUnits = split.nowUnits(bolus);
    if (nowUnits > 0) {
      dispatcher.submit(
        delivery: delivery,
        units: nowUnits,
        deliveredLastHour: deliveredLastHour,
        meal: meal,
        opensSplit: plan != null,
        onDelivered: onDelivered,
      );
    }
  }

  /// Writes the meal.
  ///
  /// The carbs are certain — the user ate them — so the meal is always recorded.
  /// The insulin is only recorded at [BolusDeliveryResult.recordedUnits], which
  /// is zero unless a dose is known to have gone in. A refused or unconfirmed
  /// pump dose therefore logs the meal WITHOUT insulin: understating it can be
  /// corrected by logging the dose afterwards, whereas insulin in the log that
  /// never reached the body would suppress the next dose through IOB.
  /// Logs the dose. A pre-bolus goes in without carbs: they only sized it, and
  /// the meal is logged when it is eaten, so they count once, from then.
  Future<Meal> _record(
    MealState meals,
    int glucose,
    BolusDeliveryResult outcome, {
    bool asPreBolus = false,
  }) async {
    final meal = Meal(
      time: DateTime.now(),
      carbs: asPreBolus ? 0 : _carbs,
      glucoseMgdl: glucose,
      bolus: outcome.recordedUnits,
      entries: asPreBolus ? const [] : _mealEntries,
      deliveredByPump: outcome.byPump,
    );
    await meals.addMeal(meal);
    return meal;
  }

  @override
  Widget build(BuildContext context) {
    final usesPump = _delivery.usesPump;
    return PhotoMealLeaveGuard(
      waiting: () => _photoTakenAt != null,
      child: _scaffold(usesPump),
    );
  }

  Widget _scaffold(bool usesPump) {
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: LocaleText('injection.title'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                children: [
                  _mealCard(),
                  const SizedBox(height: 12),
                  _glucoseCard(),
                  const SizedBox(height: 12),
                  _bolusCard(context, usesPump),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
              child: InjectionConfirmButton(
                bolus: _pumpBusy(usesPump) ? null : _confirmableBolus,
                usesPump: usesPump,
                onConfirmed: _confirmed,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The meal group: carbs typed by hand or estimated from a photo, plus any
  /// products picked from the food database, whose carbs add to that amount.
  /// With foods on the meal, their protein, fat and energy show below, since
  /// a fatty meal may call for a split bolus, and how a similar meal went.
  Widget _mealCard() {
    return InjectionCard(
      icon: PhosphorIconsBold.forkKnife,
      titleKey: 'injection.carbs',
      trailing: PhotoCarbsButton(
        onEstimate: (estimate) {
          _takeEstimate(estimate);
          _recompute();
        },
      ),
      children: [
        InjectionNumberField(
          controller: _carbsController,
          suffix: 'g',
          autofocus: widget.estimate == null,
        ),
        if (_photoEstimate case final estimate?)
          PhotoCarbsNotice(
            estimate: estimate,
            onRecount: _recount,
            onEdit: _editFood,
          ),
        if (_photoEstimate?.absorption case final absorption?)
          PhotoAbsorptionNote(absorption: absorption),
        if (_photoEstimate != null)
          for (final revision in _revisions.shown())
            PhotoRevisionNote(
              revision: revision,
              counted: _revisions.counts(revision),
              onChanged: (counted) => _countRevision(revision, counted),
            ),
        if (_photoEstimate == null) ...[
          const SizedBox(height: 10),
          InjectionProductsTab(
            onItemsChanged: _onProductItems,
            manualCarbs: _manualCarbs,
          ),
        ],
        if (_mealEntries.isNotEmpty) ...[
          MealNutrientsStrip(meal: _draftMeal),
          if (_photoEstimate == null) MealMemoryNote(draft: _draftMeal),
        ],
      ],
    );
  }

  /// The meal as it would be logged now, so the nutrient strip reads the same
  /// totals the meal log shows afterwards. Glucose and bolus play no part there.
  Meal get _draftMeal => Meal(
    time: DateTime.now(),
    carbs: _carbs,
    glucoseMgdl: 0,
    bolus: 0,
    entries: _mealEntries,
  );

  /// Writes the estimated carbs, rounded to whole grams, into the carbs field,
  /// replacing what was typed there. The field stays editable, and the listener
  /// recomputes the suggestion as for any typed value. The photo's foods take
  /// the place of the product picker, which is hidden from now on, so products
  /// picked before are dropped rather than counted on out of sight.
  void _takeEstimate(PhotoEstimate estimate) {
    _photoEstimate = estimate;
    _revisions = PhotoRevisions.of(estimate, context.read<MealState>().meals);
    _photoTakenAt = DateTime.now();
    _productEntries = const [];
    _carbsController.text = estimate.carbs.round().toString();
  }

  /// A corrected piece count moves the carbs field like any other correction.
  /// Counts a revised earlier meal into this bolus, or takes it out again,
  /// and recomputes the suggestion like any other input.
  void _countRevision(PhotoRevision revision, bool counted) {
    _revisions.count(revision, counted: counted);
    _recompute();
  }

  void _recount(PhotoEstimateItem item, int count) {
    _replaceFood(item, item.recounted(count));
  }

  /// Opens a photographed food's nutrients for correction. Every edit lands
  /// at once, so [current] tracks the food the estimate now holds, which is
  /// also the one the sheet's remove button takes off the list.
  void _editFood(PhotoEstimateItem item) {
    var current = item;
    showMealEntryNutrients(
      context,
      item.entry(),
      (changed) {
        final corrected = current.corrected(changed);
        _replaceFood(current, corrected);
        current = corrected;
      },
      sourceKey: item.sourceKey,
      onRemove: () => _correctEstimate(_photoEstimate!.without(current)),
    );
  }

  void _replaceFood(PhotoEstimateItem item, PhotoEstimateItem replacement) {
    _correctEstimate(_photoEstimate!.replaced(item, replacement));
  }

  /// A corrected or removed food moves the carbs field by the difference it
  /// makes, so a total the user typed over keeps its own correction: 70 typed,
  /// one macaroon of 12 g fewer, 58. Never below zero. With the last food
  /// removed nothing of the photo is left, and the product picker returns. The
  /// revisions that photo brought go with it, so none stays counted unseen.
  void _correctEstimate(PhotoEstimate estimate) {
    final corrected = _manualCarbs + estimate.carbs - _photoEstimate!.carbs;
    setState(() {
      _photoEstimate = estimate.items.isEmpty ? null : estimate;
      if (estimate.items.isEmpty) {
        _revisions = PhotoRevisions.none();
      }
      _carbsController.text = corrected
          .clamp(0, double.infinity)
          .round()
          .toString();
    });
  }

  /// The current glucose group, prefilled from the latest reading.
  Widget _glucoseCard() {
    return InjectionCard(
      icon: PhosphorIconsBold.drop,
      titleKey: 'injection.glucose',
      children: [
        InjectionNumberField(controller: _glucoseController, suffix: 'mg/dL'),
      ],
    );
  }

  /// The suggested (still editable) bolus, followed by the active-insulin note
  /// that explains why the number was reduced; with a pod, where it goes.
  Widget _bolusCard(BuildContext context, bool usesPump) {
    return InjectionCard(
      icon: PhosphorIconsBold.syringe,
      titleKey: 'injection.bolus',
      emphasised: true,
      trailing: usesPump ? const InjectionPumpTag() : null,
      children: [
        InjectionNumberField(
          controller: _bolusController,
          suffix: Locales.string(context, 'injection.bolus.unit'),
          large: true,
          errorText: _exceedsMax
              ? Locales.string(
                  context,
                  'injection.bolus.exceeds_max',
                  params: ['$_maxBolus'],
                )
              : null,
        ),
        _activeInsulinNote(),
        PreBolusMarkSwitch(
          offered: _preBolusMark.allowed,
          marked: _asPreBolus,
          forMeal: _preBolusMark.forMeal,
          onChanged: (marked) => setState(() => _asPreBolus = marked),
        ),
        _preBolusNote(),
        if (_pumpBusy(usesPump))
          _bolusNote(Locales.string(context, 'pump.bolus.already_running')),
        if (_splitOffered)
          InjectionSplitBolus(
            available: _serviceRunning,
            choice: _split,
            bolus: _bolus ?? 0,
            hintKey: _splitHintKey,
            onChanged: (choice) => setState(() => _ownSplit = choice),
          ),
        EatWaitPreview(
          carbs: _carbs,
          fat: _draftMeal.fat ?? 0,
          applies: _eatWaitApplies,
          readGlucose: () => _loopGlucose(context.read<CgmController>()),
        ),
        if (_recoveryBolus.applies)
          _bolusNote(
            Locales.string(
              context,
              'injection.recovery_bolus',
              params: ['${_recoveryBolus.percent}'],
            ),
          ),
      ],
    );
  }

  /// States the active insulin the suggestion below was reduced by, so the number
  /// in the bolus field is never an unexplained one. Hidden while nothing is
  /// active: "0.0 U on board" carries no information and would only make the
  /// sheet look busier.
  /// The insulin already working, as ONE number.
  ///
  /// Not split into what came from a dose and what came from the pump. The
  /// suggestion below is computed from the total, so the total is what explains
  /// it; a breakdown here invites doing arithmetic on a sheet where the only
  /// question is how much to give now. The split is on the active-insulin page
  /// for anyone who wants it.
  ///
  /// A waiting pre-bolus is left out here and named by [_preBolusNote]: it is
  /// taken off the whole dose, not only the correction.
  Widget _activeInsulinNote() {
    final units = _activeInsulin - _preBolus.activeUnits();
    if (units <= 0) {
      return const SizedBox.shrink();
    }
    return _bolusNote(
      Locales.string(
        context,
        'injection.active_insulin',
        params: [sportDecimal(units, 1)],
      ),
    );
  }

  /// Names the pre-bolus the suggestion was reduced by.
  Widget _preBolusNote() {
    final units = _preBolus.activeUnits();
    if (units <= 0) {
      return const SizedBox.shrink();
    }
    return _bolusNote(
      Locales.string(
        context,
        'injection.pre_bolus',
        params: [sportDecimal(units, 1)],
      ),
    );
  }

  /// One muted line under the bolus field that explains its number.
  Widget _bolusNote(String text) {
    final muted = context.ink.muted;
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 4),
      child: Row(
        spacing: 8,
        children: [
          Icon(PhosphorIconsRegular.info, size: 16, color: muted),
          Expanded(
            child: Text(text, style: InkText.label.copyWith(color: muted)),
          ),
        ],
      ),
    );
  }
}
