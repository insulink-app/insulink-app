import 'package:flutter/material.dart';
import 'package:insulink/src/ai_chat/ai_glucose_trace.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/profile/tuning/ai/ai_appear.dart';
import 'package:insulink/src/profile/tuning/ai/ai_thinking.dart';
import 'package:provider/provider.dart';

/// The model's turn while it works, in the shape of the answer to come: the
/// user's own last day of glucose with a light reading along it, and the
/// status line below. Only the status line when there is hardly any glucose.
class AiChatWaiting extends StatefulWidget {
  const AiChatWaiting({super.key, required this.onCancel});

  static const window = Duration(hours: 24);
  static const fewestReadings = 12;

  final VoidCallback onCancel;

  @override
  State<AiChatWaiting> createState() => _AiChatWaitingState();
}

class _AiChatWaitingState extends State<AiChatWaiting> {
  late final Map<int, int> _readings = context
      .read<CgmController>()
      .archiveSince(AiChatWaiting.window);

  @override
  Widget build(BuildContext context) {
    return AiAppear(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: const BorderRadius.all(
            Radius.circular(18),
          ).copyWith(bottomLeft: const Radius.circular(4)),
        ),
        child: Column(
          children: [
            if (_readings.length >= AiChatWaiting.fewestReadings)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: AiGlucoseTrace(readings: _readings),
              ),
            AiThinking(onCancel: widget.onCancel),
          ],
        ),
      ),
    );
  }
}
