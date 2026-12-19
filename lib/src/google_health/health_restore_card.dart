import 'package:flutter/material.dart';
import 'package:insulink/src/base/restore_offer_card.dart';
import 'package:insulink/src/google_health/google_health_state.dart';
import 'package:insulink/src/google_health/health_restore_wish.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// Offers to connect Google Health again when the account remembers it as
/// connected ([HealthRestoreWish]). Renders nothing otherwise.
class HealthRestoreCard extends StatefulWidget {
  const HealthRestoreCard({super.key});

  @override
  State<HealthRestoreCard> createState() => _HealthRestoreCardState();
}

class _HealthRestoreCardState extends State<HealthRestoreCard> {
  static const _wish = HealthRestoreWish();

  bool _open = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final open = await _wish.isOpen();
    if (mounted) {
      setState(() {
        _open = open;
        _busy = false;
      });
    }
  }

  /// A refused permission leaves the card standing: the wish is still open.
  Future<void> _connect() async {
    setState(() => _busy = true);
    await context.read<GoogleHealthState>().connect();
    await _load();
  }

  Future<void> _dismiss() async {
    await _wish.dismiss();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return const SizedBox.shrink();
    }
    return RestoreOfferCard(
      icon: PhosphorIconsBold.heartbeat,
      titleKey: 'health_restore.title',
      detail: Locales.string(context, 'health_restore.detail'),
      secondaryLabelKey: 'health_restore.dismiss',
      onSecondary: _busy ? null : _dismiss,
      primaryLabelKey: 'health_restore.use',
      onPrimary: _busy ? null : _connect,
    );
  }
}
