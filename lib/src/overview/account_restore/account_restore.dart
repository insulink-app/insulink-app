import 'package:flutter/material.dart';
import 'package:insulink/main.dart';
import 'package:insulink/src/base/restore_offer_card.dart';
import 'package:insulink/src/cgm/cgm_controller.dart';
import 'package:insulink/src/google_health/google_health_state.dart';
import 'package:insulink/src/google_health/health_restore_card.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/overview/account_restore/account_restore_offers.dart';
import 'package:insulink/src/overview/sensor_restore_offer.dart';
import 'package:insulink/src/profile/remote_review/remote_settings_approval.dart';
import 'package:insulink/src/profile/remote_review/remote_settings_card.dart';
import 'package:insulink/src/pump/pod_controller.dart';
import 'package:insulink/src/pump/pod_restore_adoption.dart';
import 'package:insulink/src/pump/pod_restore_card.dart';
import 'package:insulink/src/sensor/control/libre3_scan_flow.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';

/// What the account holds for this phone, at the top of the overview.
///
/// With two or more things on offer (a reinstall typically has settings, a
/// sensor and a pod) it is ONE box that takes over all of them. "One by one"
/// opens the single boxes instead, because each has an answer of its own that
/// one button cannot give: the pod is gone, discard the settings, not now.
/// With a single offer its own box is shown straight away.
///
/// ponytail: the single boxes read their offer themselves, so the account is
/// asked a second time when they show. Hand the loaded offers down if that
/// read ever matters.
class AccountRestore extends StatefulWidget {
  const AccountRestore({super.key});

  @override
  State<AccountRestore> createState() => _AccountRestoreState();
}

class _AccountRestoreState extends State<AccountRestore> {
  AccountRestoreOffers? _offers;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final offers = await AccountRestoreOffers.load(context);
    if (mounted) {
      setState(() => _offers = offers);
    }
  }

  /// Takes over everything, settings first. Stops before anything else when
  /// the user does not confirm them: the pod must not get a default profile.
  /// Whatever did not work out (a cancelled scan, a refused permission) shows
  /// as its own box afterwards.
  Future<void> _useAll(AccountRestoreOffers offers) async {
    final cgm = context.read<CgmController>();
    final pod = context.read<PodController>();
    final health = context.read<GoogleHealthState>();
    setState(() => _busy = true);
    final held = offers.settings.isNotEmpty;
    if (held && !await const RemoteSettingsApproval().apply(context)) {
      setState(() => _busy = false);
      return;
    }
    if (offers.sensors != null && !await cgm.restoreSensors(offers.sensors!)) {
      if (mounted) {
        await Libre3ScanFlow(controller: cgm).run(context);
      }
    }
    if (offers.pod != null) {
      await PodRestoreAdoption(pod).run(offers.pod!);
    }
    if (offers.health) {
      await health.connect();
    }
    if (!mounted) {
      return;
    }
    _showSingle();
    if (held) {
      InsulinkApp.reload(context);
    }
  }

  void _showSingle() {
    setState(() {
      _busy = false;
      _offers = const AccountRestoreOffers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final offers = _offers;
    if (offers == null) {
      return const SizedBox.shrink();
    }
    if (!offers.isSeveral) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RemoteSettingsCard(),
          SensorRestoreOffer(),
          PodRestoreCard(),
          HealthRestoreCard(),
        ],
      );
    }
    return RestoreOfferCard(
      icon: PhosphorIconsBold.cloudArrowDown,
      titleKey: 'overview.restore_all.title',
      detail: offers.itemKeys
          .map((key) => Locales.string(context, key))
          .join(', '),
      secondaryLabelKey: 'overview.restore_all.single',
      onSecondary: _busy ? null : _showSingle,
      primaryLabelKey: 'overview.restore_all.use',
      onPrimary: _busy ? null : () => _useAll(offers),
    );
  }
}
