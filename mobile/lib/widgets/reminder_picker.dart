import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/event_reminder.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';

/// Hatırlatma zamanı seçtirir: başlangıçtan kaç dakika önce.
/// [taken] içindeki zamanlar listelenmez. Vazgeçilirse null döner.
Future<int?> showReminderPicker(
  BuildContext context, {
  required bool isAllDay,
  Set<int> taken = const {},
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _ReminderSheet(isAllDay: isAllDay, taken: taken),
);

/// Özel hatırlatmada seçilebilen birimler.
enum _Unit {
  minute('Dakika', 1),
  hour('Saat', 60),
  day('Gün', ReminderTimes.minutesPerDay),
  week('Hafta', 7 * ReminderTimes.minutesPerDay);

  const _Unit(this.label, this.minutes);

  final String label;
  final int minutes;
}

class _ReminderSheet extends StatefulWidget {
  final bool isAllDay;
  final Set<int> taken;

  const _ReminderSheet({required this.isAllDay, required this.taken});

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  late final _amount = TextEditingController(
    text: widget.isAllDay ? '1' : '45',
  );

  bool _isCustom = false;
  _Unit _unit = _Unit.minute;

  /// Tüm gün etkinliklerinde hatırlatmanın saati.
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  int? get _customMinutes {
    final amount = int.tryParse(_amount.text);
    if (amount == null) return null;

    return widget.isAllDay
        ? ReminderTimes.joinAllDay(
            days: amount,
            timeOfDay: _time.hour * 60 + _time.minute,
          )
        : amount * _unit.minutes;
  }

  String? get _customError {
    final minutes = _customMinutes;

    if (minutes == null) return 'Bir sayı gir.';
    if (minutes > ReminderTimes.maxMinutes) return 'En fazla 4 hafta önce.';
    if (widget.taken.contains(minutes)) return 'Bu hatırlatıcı zaten ekli.';
    return null;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  String _label(int minutes) =>
      ReminderTimes.label(minutes, isAllDay: widget.isAllDay);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _isCustom ? _buildCustom() : _buildPresets(),
          ),
        ),
      ),
    ),
  );

  Widget _buildTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
    child: Text(title, style: context.text.titleLarge),
  );

  List<Widget> _buildPresets() => [
    _buildTitle('Hatırlatıcı ekle'),
    for (final minutes in ReminderTimes.presets(isAllDay: widget.isAllDay))
      if (!widget.taken.contains(minutes))
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(_label(minutes)),
          onTap: () => Navigator.pop(context, minutes),
        ),
    ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      title: const Text('Özel…'),
      onTap: () => setState(() => _isCustom = true),
    ),
  ];

  List<Widget> _buildCustom() {
    final error = _customError;

    return [
      _buildTitle('Özel hatırlatıcı'),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Row(
          children: [
            SizedBox(
              width: 84,
              child: TextField(
                controller: _amount,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: context.text.titleLarge,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: widget.isAllDay
                  ? Row(
                      children: [
                        Expanded(
                          child: Text(
                            'gün önce, saat',
                            style: context.text.bodyLarge,
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _pickTime,
                          child: Text(
                            Dates.minutesToTime(_time.hour * 60 + _time.minute),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      '${_unit.label.toLowerCase()} önce',
                      style: context.text.bodyLarge,
                    ),
            ),
          ],
        ),
      ),
      if (!widget.isAllDay)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: SegmentedButton<_Unit>(
            showSelectedIcon: false,
            segments: [
              for (final unit in _Unit.values)
                ButtonSegment(value: unit, label: Text(unit.label)),
            ],
            selected: {_unit},
            onSelectionChanged: (selection) =>
                setState(() => _unit = selection.first),
          ),
        ),
      Container(
        margin: const EdgeInsets.fromLTRB(24, 18, 24, 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.raised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              error == null
                  ? Icons.notifications_none_rounded
                  : Icons.error_outline_rounded,
              size: 19,
              color: error == null
                  ? context.scheme.primary
                  : context.scheme.error,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                error ?? _label(_customMinutes!),
                style: context.text.titleSmall?.copyWith(
                  color: error == null ? null : context.scheme.error,
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _isCustom = false),
                child: const Text('Geri'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: error == null
                    ? () => Navigator.pop(context, _customMinutes)
                    : null,
                child: const Text('Ekle'),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}
