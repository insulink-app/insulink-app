import 'dart:async';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:insulink/src/base/action_buttons.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/basal/profile_basal_state.dart';
import 'package:insulink/src/profile/bolus/profile_bolus_state.dart';
import 'package:insulink/src/profile/glucose/profile_glucose_state.dart';
import 'package:insulink/src/profile/tuning/ai/ai_appear.dart';
import 'package:insulink/src/profile/tuning/ai/ai_consent.dart';
import 'package:insulink/src/profile/tuning/ai/ai_consent_prompt.dart';
import 'package:insulink/src/profile/tuning/ai/ai_profile_scan.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_client.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_request.dart';
import 'package:insulink/src/profile/tuning/ai/ai_suggestion_result.dart';
import 'package:insulink/src/profile/tuning/ai/ai_thinking.dart';
import 'package:insulink/src/profile/tuning/tuning_sources.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// "Ask AI": sends the settings, the per-block statistics and the
/// deterministic suggestions through the user's server to Anthropic's model and
/// shows its advisory answer (`docs/AI_SUGGESTIONS.md`). Only after the user
/// agreed to that on this phone ([AiConsent]); nothing it says is applied.
class AiSuggestionsCard extends StatefulWidget {
  const AiSuggestionsCard({
    super.key,
    this.client = const HttpAiSuggestionClient(),
  });

  final AiSuggestionClient client;

  @override
  State<AiSuggestionsCard> createState() => _AiSuggestionsCardState();
}

class _AiSuggestionsCardState extends State<AiSuggestionsCard> {
  bool _consent = false;
  Completer<void>? _running;
  AiSuggestionOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    const AiConsent().load().then((granted) {
      if (mounted) {
        setState(() => _consent = granted);
      }
    });
  }

  void _accept() {
    setState(() => _consent = true);
    const AiConsent().accept();
  }

  AiSuggestionRequest _request() => AiSuggestionRequest(
    sources: TuningSources.of(context),
    bolus: context.read<ProfileBolusState>(),
    basal: context.read<ProfileBasalState>(),
    glucose: context.read<ProfileGlucoseState>(),
    locale: Locales.lang,
  );

  /// The request body, built on a background isolate once the waiting
  /// animation has drawn its first frame: built here it held the frame back,
  /// so the button seemed to hang with no animation.
  Future<Map<String, Object>> _body() async {
    await WidgetsBinding.instance.endOfFrame;
    return Isolate.run(_request().detached().toJson);
  }

  /// Asks once; a second tap while running is impossible, the button is gone.
  Future<void> _ask() async {
    final running = Completer<void>();
    setState(() {
      _running = running;
      _outcome = null;
    });
    final body = await _body();
    if (!mounted || running.isCompleted) {
      return;
    }
    final outcome = await widget.client.ask(
      context,
      body,
      abortTrigger: running.future,
    );
    if (!mounted || running.isCompleted) {
      return;
    }
    setState(() {
      _running = null;
      _outcome = outcome;
    });
  }

  void _cancel() {
    _running?.complete();
    setState(() => _running = null);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkPanel(child: _controls()),
        if (_outcome case final outcome?)
          AiAppear(child: AiSuggestionResult(outcome: outcome)),
      ],
    );
  }

  /// Until accepted what is sent where and the accept button, then the ask
  /// button, in the page's one panel.
  Widget _controls() {
    if (!_consent) {
      return AiConsentPrompt(onAccepted: _accept);
    }
    return _action();
  }

  Widget _action() {
    if (_running != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AiProfileScan(rates: context.watch<ProfileBasalState>().active.rates),
          const SizedBox(height: 12),
          AiThinking(onCancel: _cancel),
        ],
      );
    }
    return SecondaryActionButton(
      labelKey: 'profile.suggestions.ai.ask',
      icon: PhosphorIconsBold.sparkle,
      onPressed: _ask,
    );
  }
}
