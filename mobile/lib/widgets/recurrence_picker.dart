import 'package:flutter/material.dart';

import '../models/recurrence_rule.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';

/// Seçim yapıldığında dönen sonuç; [rule] null ise etkinlik tekrarlanmaz.
typedef RecurrenceChoice = ({RecurrenceRule? rule});

/// Tekrar seçeneklerini açar. Vazgeçilirse null döner.
Future<RecurrenceChoice?> showRecurrencePicker(
  BuildContext context, {
  required DateTime start,
  required RecurrenceRule? current,
}) => showModalBottomSheet<RecurrenceChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _RecurrenceSheet(start: start, current: current),
);

class _RecurrenceSheet extends StatefulWidget {
  final DateTime start;
  final RecurrenceRule? current;

  const _RecurrenceSheet({required this.start, required this.current});

  @override
  State<_RecurrenceSheet> createState() => _RecurrenceSheetState();
}

class _RecurrenceSheetState extends State<_RecurrenceSheet> {
  late final List<RecurrenceRule> _presets;
  late RecurrenceRule _custom;
  late bool _isCustom;

  /// Karşılaştırma için bitiş tarihi olmadan mevcut kural.
  late final RecurrenceRule? _current;

  @override
  void initState() {
    super.initState();

    final weekday = widget.start.weekday;

    _presets = [
      const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      if (weekday <= DateTime.friday)
        const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          weekdays: {1, 2, 3, 4, 5},
        ),
      RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        weekdays: {weekday},
      ),
      RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        weekdays: {weekday},
      ),
      const RecurrenceRule(frequency: RecurrenceFrequency.monthly),
      const RecurrenceRule(frequency: RecurrenceFrequency.yearly),
    ];

    _current = widget.current?.copyWith(until: () => null);
    _isCustom = _current != null && !_presets.contains(_current);
    _custom =
        _current ??
        RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          weekdays: {weekday},
        );
  }

  /// Seçilen kurala, daha önce belirlenmiş bitiş tarihini taşır.
  void _select(RecurrenceRule? rule) => Navigator.pop(context, (
    rule: rule?.copyWith(until: () => widget.current?.until),
  ));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: _isCustom ? _buildCustom() : _buildPresets(),
        ),
      ),
    );
  }

  Widget _buildPresets() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _buildTitle('Tekrar'),
      _buildOption(
        'Tekrarlanmaz',
        isSelected: _current == null,
        onTap: () => _select(null),
      ),
      for (final preset in _presets)
        _buildOption(
          preset.describe(widget.start),
          isSelected: preset == _current,
          onTap: () => _select(preset),
        ),
      _buildOption(
        'Özel…',
        isSelected: false,
        onTap: () => setState(() => _isCustom = true),
      ),
    ],
  );

  Widget _buildTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
    child: Text(title, style: context.text.titleLarge),
  );

  Widget _buildOption(
    String label, {
    required bool isSelected,
    required VoidCallback onTap,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
    title: Text(
      label,
      style: context.text.bodyLarge?.copyWith(
        color: isSelected ? context.scheme.primary : null,
        fontWeight: isSelected ? FontWeight.w600 : null,
      ),
    ),
    trailing: isSelected
        ? Icon(Icons.check_rounded, color: context.scheme.primary)
        : null,
    onTap: onTap,
  );

  // ---------------------------------------------------------------

  Widget _buildCustom() {
    final frequency = _custom.frequency;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTitle('Özel tekrar'),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: SegmentedButton<RecurrenceFrequency>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: RecurrenceFrequency.daily,
                label: Text('Gün'),
              ),
              ButtonSegment(
                value: RecurrenceFrequency.weekly,
                label: Text('Hafta'),
              ),
              ButtonSegment(
                value: RecurrenceFrequency.monthly,
                label: Text('Ay'),
              ),
              ButtonSegment(
                value: RecurrenceFrequency.yearly,
                label: Text('Yıl'),
              ),
            ],
            selected: {frequency},
            onSelectionChanged: (selection) => setState(
              () => _custom = _custom.copyWith(
                frequency: selection.first,
                weekdays: {widget.start.weekday},
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('Tekrar aralığı', style: context.text.bodyLarge),
              ),
              _Stepper(
                value: _custom.interval,
                label: '${_custom.interval} ${frequency.unit}',
                onChanged: (value) =>
                    setState(() => _custom = _custom.copyWith(interval: value)),
              ),
            ],
          ),
        ),
        if (frequency == RecurrenceFrequency.weekly)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                for (var weekday = 1; weekday <= 7; weekday++)
                  Expanded(child: _buildWeekday(weekday)),
              ],
            ),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(24, 10, 24, 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.colors.raised,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                Icons.repeat_rounded,
                size: 19,
                color: context.scheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _custom.describe(widget.start),
                  style: context.text.titleSmall,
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
                  onPressed: () => _select(_custom),
                  child: const Text('Uygula'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWeekday(int weekday) {
    // Etkinliğin kendi günü kuraldan çıkarılamaz.
    final isStart = weekday == widget.start.weekday;
    final isSelected = _custom.weekdays.contains(weekday) || isStart;

    return Semantics(
      button: true,
      selected: isSelected,
      label: Dates.weekdayNames[weekday - 1],
      excludeSemantics: true,
      child: InkResponse(
        radius: 24,
        onTap: isStart
            ? null
            : () => setState(() {
                final weekdays = {..._custom.weekdays};
                if (!weekdays.remove(weekday)) weekdays.add(weekday);
                _custom = _custom.copyWith(weekdays: weekdays);
              }),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? context.scheme.primary
                  : context.colors.raised,
              shape: BoxShape.circle,
            ),
            child: Text(
              Dates.weekdayShort(weekday),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? context.scheme.onPrimary
                    : context.colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  static const _max = 99;

  final int value;
  final String label;
  final ValueChanged<int> onChanged;

  const _Stepper({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Azalt',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove_circle_outline_rounded),
      ),
      SizedBox(
        width: 74,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: context.text.titleMedium,
        ),
      ),
      IconButton(
        tooltip: 'Artır',
        onPressed: value < _max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add_circle_outline_rounded),
      ),
    ],
  );
}
