import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../models/event_reminder.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import 'common.dart';
import 'event_actions.dart';

/// Etkinliğin ayrıntılarını alttan açılan sayfada gösterir.
Future<void> showEventDetails(BuildContext context, CalendarEvent event) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _EventDetailsSheet(
      event: event,
      // Sayfa kapandıktan sonra da geçerli olan bağlam.
      actions: EventActions(context),
    ),
  );
}

class _EventDetailsSheet extends StatelessWidget {
  final CalendarEvent event;
  final EventActions actions;

  const _EventDetailsSheet({required this.event, required this.actions});

  void _close(BuildContext context, VoidCallback action) {
    Navigator.pop(context);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final tone = context.eventTone(event);
    final schedule = event.scheduleLines;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 9, right: 16),
                  decoration: BoxDecoration(
                    color: tone.accent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                Expanded(
                  child: Text(event.title, style: context.text.headlineSmall),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow(
              icon: Icons.schedule_rounded,
              title: schedule.first,
              subtitle: schedule.elementAtOrNull(1),
            ),
            if (event.recurrence case final rule?)
              _DetailRow(
                icon: Icons.repeat_rounded,
                title: rule.describe(event.start),
              ),
            for (final reminder in event.reminders)
              _ReminderRow(reminder: reminder, isAllDay: event.isAllDay),
            if (event.location case final location?)
              _DetailRow(icon: Icons.place_outlined, title: location),
            if (event.categoryName case final category?)
              _DetailRow(
                icon: categoryIcon(event.categoryIconKey),
                iconColor: context.toneOf(event.categoryColorHex).accent,
                title: category,
              ),
            if (event.calendarName case final calendar?)
              _DetailRow(
                icon: event.isHoliday
                    ? Icons.flag_outlined
                    : Icons.calendar_today_rounded,
                iconColor: context.toneOf(event.calendarColorHex).accent,
                title: calendar,
              ),
            if (event.description case final description? when !event.isHoliday)
              _DetailRow(icon: Icons.notes_rounded, title: description),
            if (!event.isHoliday) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () =>
                          _close(context, () => actions.edit(event)),
                      icon: const Icon(Icons.edit_rounded, size: 19),
                      label: const Text('Düzenle'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _SquareAction(
                    icon: Icons.copy_rounded,
                    tooltip: 'Çoğalt',
                    onPressed: () =>
                        _close(context, () => actions.duplicate(event)),
                  ),
                  const SizedBox(width: 10),
                  _SquareAction(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Sil',
                    color: context.scheme.error,
                    onPressed: () =>
                        _close(context, () => actions.delete(event)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Hatırlatıcı; sağdaki düğmeyle açılıp kapatılır.
class _ReminderRow extends StatefulWidget {
  final EventReminder reminder;
  final bool isAllDay;

  const _ReminderRow({required this.reminder, required this.isAllDay});

  @override
  State<_ReminderRow> createState() => _ReminderRowState();
}

class _ReminderRowState extends State<_ReminderRow> {
  late bool _isEnabled = widget.reminder.isEnabled;

  Future<void> _toggle() async {
    final store = AppScope.of(context).store;
    final value = !_isEnabled;

    setState(() => _isEnabled = value);

    final isSaved = await runWithErrorMessage(
      context,
      () => store.setReminderEnabled(widget.reminder, value),
    );
    if (!isSaved && mounted) setState(() => _isEnabled = !value);
  }

  @override
  Widget build(BuildContext context) => _DetailRow(
    icon: _isEnabled
        ? Icons.notifications_none_rounded
        : Icons.notifications_off_outlined,
    title: ReminderTimes.label(
      widget.reminder.minutesBefore,
      isAllDay: widget.isAllDay,
    ),
    trailing: TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(56, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: _toggle,
      child: Text(_isEnabled ? 'Kapat' : 'Aç'),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const _DetailRow({
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Padding(
    // Düğmeli satır, düğmenin dokunma alanı kadar yüksektir.
    padding: EdgeInsets.symmetric(vertical: trailing == null ? 8 : 0),
    child: Row(
      crossAxisAlignment: trailing == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 12, top: 1),
          child: Icon(icon, size: 20, color: iconColor ?? context.colors.muted),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                title,
                style: context.text.bodyLarge?.copyWith(
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.muted,
                    height: 1.4,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class _SquareAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color? color;
  final VoidCallback onPressed;

  const _SquareAction({
    required this.icon,
    required this.tooltip,
    this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 21),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(48),
      foregroundColor: color ?? context.scheme.onSurface,
      backgroundColor: context.colors.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
