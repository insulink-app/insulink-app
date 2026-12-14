import 'package:flutter/material.dart';

/// Brings a fresh AI result in: faded up and lifted 8 px into place, once,
/// in answer to the request that produced it.
class AiAppear extends StatelessWidget {
  const AiAppear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, shown, child) => Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, (1 - shown) * 8),
          child: child,
        ),
      ),
    );
  }
}
