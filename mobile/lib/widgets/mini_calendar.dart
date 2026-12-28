import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../utils/dates.dart';
import 'day_cell.dart';

/// Ay adına dokununca açılan, hızlı tarih seçmeye yarayan küçük takvim.
class MiniCalendar extends StatefulWidget {
  final DateTime selectedDay;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<DateTime> onMonthChanged;

  const MiniCalendar({
    super.key,
    required this.selectedDay,
    required this.onDaySelected,
    required this.onMonthChanged,
  });

  @override
  State<MiniCalendar> createState() => _MiniCalendarState();
}

class _MiniCalendarState extends State<MiniCalendar> {
  /// Açıldığı günden geriye ve ileriye doğru gidilebilen yıl sayısı.
  /// Daha uzak tarihler için yıl görünümü kullanılır.
  static const _yearRange = 15;

  late DateTime _focusedDay = widget.selectedDay;
  late final _firstDay = DateTime.utc(widget.selectedDay.year - _yearRange);
  late final _lastDay = DateTime.utc(
    widget.selectedDay.year + _yearRange,
    12,
    31,
  );

  @override
  void initState() {
    super.initState();
    _watchMonth();
  }

  void _watchMonth() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) AppScope.of(context).store.watch(_focusedDay, _focusedDay);
  });

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final store = scope.store;
    final settings = scope.settings;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => TableCalendar<CalendarEvent>(
          locale: Dates.locale,
          firstDay: _firstDay,
          lastDay: _lastDay,
          focusedDay: _focusedDay,
          headerVisible: false,
          rowHeight: 44,
          daysOfWeekHeight: 26,
          startingDayOfWeek:
              StartingDayOfWeek.values[settings.firstWeekday - 1],
          availableGestures: AvailableGestures.horizontalSwipe,
          onDaySelected: (day, _) =>
              widget.onDaySelected(DateTime(day.year, day.month, day.day)),
          onPageChanged: (day) {
            _focusedDay = DateTime(day.year, day.month, day.day);
            _watchMonth();
            widget.onMonthChanged(_focusedDay);
          },
          calendarBuilders: CalendarBuilders(
            dowBuilder: (context, day) => WeekdayLabel(weekday: day.weekday),
            prioritizedBuilder: (context, day, focusedDay) {
              final date = DateTime(day.year, day.month, day.day);

              return DayCell(
                day: date,
                events: store.eventsOn(date),
                isSelected: Dates.isSameDay(date, widget.selectedDay),
                isOutside: !Dates.isSameMonth(date, focusedDay),
              );
            },
          ),
        ),
      ),
    );
  }
}
