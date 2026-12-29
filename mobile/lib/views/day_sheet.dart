import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/event_actions.dart';
import '../widgets/event_card.dart';

/// Ay ızgarasının altındaki yüzey: seçili günün etkinlikleri.
class DaySheet extends StatelessWidget {
  final DateTime day;

  /// Üstteki tutamaca dokununca ızgara açılır veya kapanır. Liste
  /// ızgaranın yanındaysa null'dır ve tutamaç gösterilmez.
  final VoidCallback? onHandleTap;

  const DaySheet({super.key, required this.day, this.onHandleTap});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.sheet,
        borderRadius: onHandleTap == null
            ? const BorderRadius.only(topLeft: Radius.circular(24))
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onHandleTap case final onTap?)
                _Handle(onTap: onTap)
              else
                const SizedBox(height: 18),
              _Header(day: day, count: store.eventCountOn(day)),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(day),
                  child: _buildBody(context, store),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, CalendarStore store) {
    final events = store.eventsOn(day);

    if (events.isEmpty) {
      if (!store.isLoaded(day)) return const SizedBox(height: 80);

      return EmptyState(
        icon: Icons.wb_sunny_outlined,
        title: 'Planlanmış bir şey yok',
        action: TextButton.icon(
          onPressed: () => EventActions(context).create(day: day),
          icon: const Icon(Icons.add_rounded, size: 19),
          label: const Text('Etkinlik ekle'),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (final event in events)
            Padding(
              key: ValueKey(event.key),
              padding: const EdgeInsets.only(bottom: 8),
              child: EventCard(event: event, day: day),
            ),
        ],
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  final VoidCallback onTap;

  const _Handle({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Ay ızgarasını genişlet veya daralt',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 22,
        child: Center(
          child: Container(
            width: 34,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  final DateTime day;
  final int count;

  const _Header({required this.day, required this.count});

  @override
  Widget build(BuildContext context) {
    final relative = Dates.relativeDay(day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: Dates.dayMonth(day),
                children: [
                  TextSpan(
                    text:
                        '  ${relative ?? Dates.weekdayNames[day.weekday - 1]}',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: relative == 'Bugün'
                          ? context.scheme.primary
                          : context.colors.muted,
                    ),
                  ),
                ],
              ),
              style: context.text.titleMedium?.copyWith(fontSize: 17),
            ),
          ),
          if (count > 0)
            Text(
              '$count etkinlik',
              style: context.text.bodySmall?.copyWith(
                color: context.colors.muted,
              ),
            ),
        ],
      ),
    );
  }
}
