import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/event_reminder.dart';
import '../state/reminder_store.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/event_details.dart';
import '../widgets/notification_banner.dart';

/// Yaklaşan hatırlatmalar. Her hatırlatıcı bir kez, en yakın
/// zamanıyla listelenir; buradan açılıp kapatılabilir.
class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  /// Serinin her tekrarı ayrı gelir; listede ilki yeterlidir.
  static List<ReminderOccurrence> _nextOfEach(List<ReminderOccurrence> all) {
    final seen = <int>{};
    return all.where((o) => seen.add(o.reminder.id)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final reminders = AppScope.of(context).reminders;

    return Scaffold(
      appBar: AppBar(title: const Text('Hatırlatıcılar')),
      body: ListenableBuilder(
        listenable: reminders,
        builder: (context, _) => RefreshIndicator(
          onRefresh: reminders.sync,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              4,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              const NotificationBanner(),
              ..._buildList(context, reminders),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildList(BuildContext context, ReminderStore reminders) {
    final upcoming = reminders.upcoming;

    if (upcoming == null) {
      return [
        if (reminders.error case final error?)
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: error,
            action: TextButton(
              onPressed: reminders.sync,
              child: const Text('Tekrar dene'),
            ),
          ),
      ];
    }

    if (upcoming.isEmpty) {
      return const [
        SizedBox(height: 80),
        EmptyState(
          icon: Icons.notifications_none_rounded,
          title: 'Yaklaşan hatırlatıcı yok',
          message:
              'Etkinlik eklerken veya düzenlerken hatırlatıcı seçebilirsin.',
        ),
      ];
    }

    final byDay = <DateTime, List<ReminderOccurrence>>{};
    for (final occurrence in _nextOfEach(upcoming)) {
      byDay
          .putIfAbsent(Dates.dateOnly(occurrence.remindAt), () => [])
          .add(occurrence);
    }

    return [
      for (final MapEntry(key: day, value: items) in byDay.entries) ...[
        SectionLabel(
          [?Dates.relativeDay(day), Dates.dayMonthWeekday(day)].join(' · '),
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
        ),
        GroupCard(
          dividerIndent: 72,
          children: [
            for (final item in items)
              _ReminderTile(
                key: ValueKey((item.reminder.id, item.reminder.isEnabled)),
                occurrence: item,
              ),
          ],
        ),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        child: Text(
          'Önümüzdeki ${ReminderStore.horizon.inDays} gün gösteriliyor.',
          style: context.text.bodySmall?.copyWith(color: context.colors.muted),
        ),
      ),
    ];
  }
}

class _ReminderTile extends StatefulWidget {
  final ReminderOccurrence occurrence;

  const _ReminderTile({super.key, required this.occurrence});

  @override
  State<_ReminderTile> createState() => _ReminderTileState();
}

class _ReminderTileState extends State<_ReminderTile> {
  late bool _isEnabled = widget.occurrence.reminder.isEnabled;

  Future<void> _setEnabled(bool value) async {
    final store = AppScope.of(context).store;
    setState(() => _isEnabled = value);

    final isSaved = await runWithErrorMessage(
      context,
      () => store.setReminderEnabled(widget.occurrence.reminder, value),
    );
    if (!isSaved && mounted) setState(() => _isEnabled = !value);
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.occurrence.event;

    final details = [
      ReminderTimes.label(
        widget.occurrence.reminder.minutesBefore,
        isAllDay: event.isAllDay,
      ),
      if (event.recurrence case final rule?)
        rule.copyWith(until: () => null).describe(event.start),
    ].join(' · ');

    return InkWell(
      onTap: () => showEventDetails(context, event),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: Text(
                Dates.time(widget.occurrence.remindAt),
                style: context.text.titleSmall?.copyWith(
                  fontSize: 15,
                  color: _isEnabled ? null : context.colors.faint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ColorDot(event.effectiveColorHex, size: 9),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          event.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(
                            fontSize: 14.5,
                            color: _isEnabled ? null : context.colors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    details,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: _isEnabled, onChanged: _setEnabled),
          ],
        ),
      ),
    );
  }
}
