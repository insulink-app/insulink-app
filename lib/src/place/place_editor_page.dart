import 'package:flutter/material.dart';
import 'package:insulink/src/base/confirm_delete.dart';
import 'package:insulink/src/base/ink_panel.dart';
import 'package:insulink/src/base/labeled_field.dart';
import 'package:insulink/src/base/page_primary_button.dart';
import 'package:insulink/src/base/stepped_slider.dart';
import 'package:insulink/src/localization/locale_text.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/place/named_place.dart';
import 'package:insulink/src/place/place_radius_map.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Names a place and draws the border around it.
///
/// Opened on a [draft]: a suggestion or a routine's place that has no name yet,
/// or a saved one ([isSaved]), which can be deleted here too. Pops with true
/// once anything was stored.
class PlaceEditorPage extends StatefulWidget {
  const PlaceEditorPage({super.key, required this.draft, this.isSaved = false});

  final NamedPlace draft;
  final bool isSaved;

  /// Opens the editor; true when the places changed.
  Future<bool> open(BuildContext context) async =>
      await Navigator.of(
        context,
      ).push<bool>(MaterialPageRoute<bool>(builder: (_) => this)) ??
      false;

  @override
  State<PlaceEditorPage> createState() => _PlaceEditorPageState();
}

class _PlaceEditorPageState extends State<PlaceEditorPage> {
  static const _store = NamedPlaceStore();

  late final _name = TextEditingController(text: widget.draft.name);
  late var _center = widget.draft.center;
  late int _radius = widget.draft.radiusMeters;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final place = NamedPlace(
      id: widget.draft.id,
      name: _name.text.trim(),
      center: _center,
      radiusMeters: _radius,
    );
    await _store.save((await _store.load()).withPlace(place));
    _close();
  }

  Future<void> _delete() async {
    await _store.save((await _store.load()).without(widget.draft));
    _close();
  }

  void _close() {
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// The radius steps aside for the keyboard, so the map keeps a usable height
  /// on a small phone.
  @override
  Widget build(BuildContext context) {
    final isTyping = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: LocaleText(
          widget.isSaved
              ? 'profile.places.edit_title'
              : 'profile.places.new_title',
        ),
        actions: [if (widget.isSaved) _deleteButton(context)],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            InkSpace.panelMargin,
            8,
            InkSpace.panelMargin,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Expanded(child: _map()),
              _nameField(context),
              if (!isTyping) _radiusPanel(context),
              _saveButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deleteButton(BuildContext context) => IconButton(
    tooltip: Locales.string(context, 'profile.places.delete'),
    icon: const Icon(PhosphorIconsBold.trash),
    onPressed: () => confirmDelete(
      context,
      messageKey: 'profile.places.delete_message',
      onConfirm: _delete,
    ),
  );

  Widget _map() => Semantics(
    label: Locales.string(context, 'profile.places.drag'),
    child: InkPanel(
      padding: EdgeInsets.zero,
      child: PlaceRadiusMap(
        center: _center,
        radiusMeters: _radius,
        onMoved: (center) => setState(() => _center = center),
      ),
    ),
  );

  Widget _nameField(BuildContext context) => LabeledField(
    labelKey: 'profile.places.name',
    child: TextField(
      controller: _name,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: Locales.string(context, 'profile.places.name_hint'),
      ),
    ),
  );

  Widget _radiusPanel(BuildContext context) => InkPanel(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: LocaleText(
                'profile.places.radius',
                style: InkText.label.copyWith(color: context.ink.muted),
              ),
            ),
            Text(
              Locales.string(
                context,
                'profile.places.radius_value',
                params: ['$_radius'],
              ),
              style: InkText.row,
            ),
          ],
        ),
        SteppedSlider(
          value: _radius.toDouble(),
          min: NamedPlace.minRadiusMeters.toDouble(),
          max: NamedPlace.maxRadiusMeters.toDouble(),
          steps:
              (NamedPlace.maxRadiusMeters - NamedPlace.minRadiusMeters) ~/
              NamedPlace.radiusStepMeters,
          onChanged: (meters) => setState(() => _radius = meters.round()),
        ),
      ],
    ),
  );

  Widget _saveButton() => ListenableBuilder(
    listenable: _name,
    builder: (context, label) => PagePrimaryButton(
      onPressed: _name.text.trim().isEmpty ? null : _save,
      child: label!,
    ),
    child: const LocaleText('profile.places.save'),
  );
}
