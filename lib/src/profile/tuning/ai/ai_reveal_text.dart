import 'package:flutter/material.dart';

/// A fresh answer written out word by word, quickly: about 22 ms a word and
/// never more than [longest], so a long answer is not a wait. Selectable once
/// shown; shown at once when the system asks for no animation.
class AiRevealText extends StatefulWidget {
  const AiRevealText({super.key, required this.text, this.style});

  static const longest = Duration(milliseconds: 1400);

  final String text;
  final TextStyle? style;

  @override
  State<AiRevealText> createState() => _AiRevealTextState();
}

class _AiRevealTextState extends State<AiRevealText>
    with SingleTickerProviderStateMixin {
  late final List<String> _words = widget.text.split(RegExp(r'(?<=\s)'));
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: (_words.length * 22).clamp(
        250,
        AiRevealText.longest.inMilliseconds,
      ),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
    } else if (_progress.isDismissed) {
      _progress.forward();
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final shown = (_words.length * _progress.value).ceil();
        return SelectableText(
          _words.take(shown).join(),
          style: widget.style,
        );
      },
    );
  }
}
