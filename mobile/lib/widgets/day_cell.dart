import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';

/// Ay ızgarasında bir gün: sayı ve altında etkinlik noktaları.
///
/// [expansion] 0 iken noktalar, 1'e yaklaşırken (tam ekran ay görünümü)
/// etkinlik başlıkları gösterilir; o durumda noktalar kaybolur ve
/// sayı hücrenin üstüne küçülerek yerleşir.
class DayCell extends StatelessWidget {
  static const maxDots = 3;

  final DateTime day;
  final List<CalendarEvent> events;
  final bool isSelected;
  final bool isOutside;
  final double expansion;

  /// Günün listesi yanda durduğunda seçim, başlıklı ızgarada da görünür.
  final bool keepSelection;

  const DayCell({
    super.key,
    required this.day,
    required this.events,
    required this.isSelected,
    this.isOutside = false,
    this.expansion = 0,
    this.keepSelection = false,
  });

  @override
  Widget build(BuildContext context) {
    final isToday = Dates.isToday(day);
    final isHoliday = events.any((event) => event.isHoliday);

    final numberColor = isToday
        ? context.scheme.onPrimary
        : isOutside
        ? context.colors.faint
        : isHoliday
        ? context.colors.holiday
        : Dates.isWeekend(day)
        ? context.colors.muted
        : context.scheme.onSurface;

    final compactness = 1 - expansion;
    final selectionOpacity = keepSelection ? 1.0 : compactness;

    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.topCenter,
      children: [
        if (isSelected && selectionOpacity > 0)
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.selection.withValues(
                    alpha: selectionOpacity,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(top: 5 - 2 * expansion),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 29 - 7 * expansion,
                height: 29 - 7 * expansion,
                alignment: Alignment.center,
                decoration: isToday
                    ? BoxDecoration(
                        color: context.scheme.primary,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${day.day}',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 15.5 - 3.5 * expansion,
                    height: 1,
                    color: numberColor,
                    fontWeight: isToday || isSelected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (compactness > 0)
                Opacity(
                  opacity: compactness * (isOutside ? 0.4 : 1),
                  child: _EventDots(events: events),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EventDots extends StatelessWidget {
  final List<CalendarEvent> events;

  const _EventDots({required this.events});

  @override
  Widget build(BuildContext context) {
    // Aynı renkteki etkinlikler tek nokta sayılır.
    final colors = {for (final event in events) context.eventTone(event).accent}
        .take(DayCell.maxDots);

    return SizedBox(
      height: 8,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final color in colors)
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1.25),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

/// Izgaranın üstündeki gün adı: Pzt, Sal…
class WeekdayLabel extends StatelessWidget {
  final int weekday;

  const WeekdayLabel({super.key, required this.weekday});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      Dates.weekdayShort(weekday),
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: weekday >= DateTime.saturday
            ? context.colors.faint
            : context.colors.muted,
      ),
    ),
  );
}
