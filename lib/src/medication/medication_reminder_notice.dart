import 'package:flutter/material.dart';
import 'package:insulink/src/base/notice_banner.dart';
import 'package:insulink/src/demo/demo_mode.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Says so while Android blocks notifications: a reminder that silently never
/// comes is worse than none. Checked again whenever the app is back in front.
class MedicationReminderNotice extends StatefulWidget {
  const MedicationReminderNotice({super.key});

  @override
  State<MedicationReminderNotice> createState() =>
      _MedicationReminderNoticeState();
}

class _MedicationReminderNoticeState extends State<MedicationReminderNotice> {
  late final AppLifecycleListener _lifecycle;
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (DemoMode.enabled) {
      return;
    }
    final granted = await Permission.notification.isGranted;
    if (mounted) {
      setState(() => _blocked = !granted);
    }
  }

  /// Android asks only so often; after that only its settings page is left.
  Future<void> _allow() async {
    if ((await Permission.notification.request()).isPermanentlyDenied) {
      await openAppSettings();
    }
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (!_blocked) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: NoticeBanner(
        icon: PhosphorIconsBold.bellSlash,
        tone: NoticeTone.warning,
        actionLabelKey: 'medication.reminder.allow',
        onAction: _allow,
        child: const LocaleText('medication.reminder.blocked'),
      ),
    );
  }
}
