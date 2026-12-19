import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/pump/pod_store.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Puts every kept cycle of the automation journal on the clipboard as JSON,
/// in the shape the store writes ([PodLoopCycle.toJson]).
///
/// The journal lives on the phone only and keeps a day
/// ([PodLoopJournal.maxCycles], one cycle every five minutes), so this is the way to get the decisions
/// around an incident off the phone before they roll out. The icon turns
/// into a check for a moment, since the clipboard itself gives no sign.
class LoopJournalCopyButton extends StatefulWidget {
  const LoopJournalCopyButton({super.key, required this.cycles});

  final List<PodLoopCycle> cycles;

  /// [cycles] as the JSON text that is copied, newest first.
  static String textOf(List<PodLoopCycle> cycles) =>
      jsonEncode([for (final cycle in cycles) cycle.toJson()]);

  @override
  State<LoopJournalCopyButton> createState() => _LoopJournalCopyButtonState();
}

class _LoopJournalCopyButtonState extends State<LoopJournalCopyButton> {
  static const _confirmFor = Duration(seconds: 2);

  Timer? _revert;
  bool _copied = false;

  @override
  void dispose() {
    _revert?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(text: LoopJournalCopyButton.textOf(widget.cycles)),
    );
    if (!mounted) {
      return;
    }
    setState(() => _copied = true);
    _revert?.cancel();
    _revert = Timer(_confirmFor, _showCopyAgain);
  }

  void _showCopyAgain() {
    if (mounted) {
      setState(() => _copied = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: Locales.string(
        context,
        _copied ? 'pump.loop.journal_copied' : 'pump.loop.journal_copy',
      ),
      icon: Icon(_copied ? PhosphorIconsBold.check : PhosphorIconsBold.copy),
      onPressed: widget.cycles.isEmpty ? null : _copy,
    );
  }
}
