import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/user_calendar.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import 'common.dart';
import 'form_sheet.dart';

/// Takvim oluşturma veya düzenleme formunu alttan açar.
Future<void> showCalendarForm(BuildContext context, {UserCalendar? calendar}) =>
    showFormSheet(context, (_) => _CalendarForm(calendar: calendar));

class _CalendarForm extends StatefulWidget {
  final UserCalendar? calendar;

  const _CalendarForm({this.calendar});

  @override
  State<_CalendarForm> createState() => _CalendarFormState();
}

class _CalendarFormState extends State<_CalendarForm> {
  /// Yeni takvimlere önerilen renklerin paletteki sırası.
  /// Art arda gelenler birbirinden kolay ayırt edilir.
  static const _suggestedColors = [12, 8, 5, 3, 10, 6, 1, 4, 11, 9, 2, 13];

  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.calendar?.name);
  late final _description = TextEditingController(
    text: widget.calendar?.description,
  );
  late String _colorHex = widget.calendar?.colorHex ?? _suggestColor();
  late bool _isDefault = widget.calendar?.isDefault ?? false;

  bool _isSaving = false;
  String? _error;

  /// Yeni takvim için henüz kullanılmayan ilk rengi önerir.
  String _suggestColor() {
    final used = {
      for (final calendar in AppScope.of(context).store.calendars)
        calendar.colorHex.toUpperCase(),
    };

    for (final index in _suggestedColors) {
      final hex = colorOptions[index].hex;
      if (!used.contains(hex.toUpperCase())) return hex;
    }
    return colorOptions.first.hex;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final description = _description.text.trim();
    final error = await submitForm(
      () => AppScope.of(context).store.saveCalendar(
        id: widget.calendar?.id,
        name: _name.text.trim(),
        description: description.isEmpty ? null : description,
        colorHex: _colorHex,
        isDefault: _isDefault,
      ),
    );
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _isSaving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wasDefault = widget.calendar?.isDefault ?? false;

    return FormSheet(
      formKey: _formKey,
      title: widget.calendar == null ? 'Yeni takvim' : 'Takvimi düzenle',
      submitLabel: widget.calendar == null ? 'Oluştur' : 'Kaydet',
      isSaving: _isSaving,
      error: _error,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _name,
          autofocus: widget.calendar == null,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: 'Takvim adı',
            counterText: '',
            prefixIcon: Padding(
              padding: const EdgeInsets.all(15),
              child: ColorDot(_colorHex, size: 16),
            ),
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Takvime bir ad ver.' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _description,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Açıklama (isteğe bağlı)',
            counterText: '',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        const SizedBox(height: 18),
        ColorPicker(
          selectedHex: _colorHex,
          onSelected: (hex) => setState(() => _colorHex = hex),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: const Text('Varsayılan takvim'),
          subtitle: Text(
            wasDefault
                ? 'Değiştirmek için başka bir takvimi varsayılan yap.'
                : 'Yeni etkinlikler bu takvime eklenir.',
            style: context.text.bodySmall?.copyWith(
              color: context.colors.muted,
            ),
          ),
          value: _isDefault,
          onChanged: wasDefault
              ? null
              : (value) => setState(() => _isDefault = value),
        ),
      ],
    );
  }
}
