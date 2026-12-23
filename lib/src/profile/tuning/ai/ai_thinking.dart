import 'dart:async';

import 'package:flutter/material.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/profile/tuning/ai/ai_shimmer_text.dart';
import 'package:insulink/src/profile/tuning/ai/ai_sparkle.dart';

/// While the model works: a turning sparkle, a status line with light running
/// across it, and a quiet way to call it off. After [slowAfter] the line says
/// that a longer wait is normal. Still when the system asks for no animation.
class AiThinking extends StatefulWidget {
  const AiThinking({super.key, required this.onCancel});

  static const slowAfter = Duration(seconds: 20);

  final VoidCallback onCancel;

  @override
  State<AiThinking> createState() => _AiThinkingState();
}

class _AiThinkingState extends State<AiThinking>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final Timer _slowTimer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(AiThinking.slowAfter, _markSlow);
  }

  void _markSlow() {
    if (mounted) {
      setState(() => _slow = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _slowTimer.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _slow ? 'ai_thinking.slow' : 'ai_thinking.working';
    return Row(
      children: [
        AiSparkle(motion: _motion),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...previous, ?current],
              ),
              child: AiShimmerText(
                key: ValueKey(status),
                motion: _motion,
                text: Locales.string(context, status),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: widget.onCancel,
          child: const LocaleText('ai_thinking.cancel'),
        ),
      ],
    );
  }
}
