import 'dart:math' as math;

import '../models/calendar_event.dart';
import 'dates.dart';

/// Saat ızgarasında bir etkinliğin yeri.
class TimedSlot {
  final CalendarEvent event;

  /// Günün başından itibaren dakika.
  final int startMinute;
  final int endMinute;

  /// Sütun içindeki yatay konum ve genişlik (0–1).
  final double left;
  final double width;

  const TimedSlot({
    required this.event,
    required this.startMinute,
    required this.endMinute,
    required this.left,
    required this.width,
  });
}

/// Çakışan etkinlikleri yan yana sütunlara yerleştirir.
///
/// Birbirine değen etkinlikler bir küme oluşturur; her etkinlik kümede
/// boş olan ilk sütuna girer ve sağındaki sütunlar boşsa genişler.
List<TimedSlot> layoutTimedEvents(
  DateTime day,
  Iterable<CalendarEvent> events, {
  int minimumMinutes = 30,
}) {
  final pending = [
    for (final event in events) _Pending.on(day, event, minimumMinutes),
  ];

  pending.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    return byStart != 0 ? byStart : b.end.compareTo(a.end);
  });

  final result = <TimedSlot>[];
  var cluster = <_Pending>[];
  var clusterEnd = 0;

  void flush() {
    if (cluster.isEmpty) return;

    final columns = cluster.map((slot) => slot.column).reduce(math.max) + 1;

    for (final slot in cluster) {
      var span = 1;
      while (slot.column + span < columns &&
          !cluster.any(
            (other) =>
                other.column == slot.column + span && other.overlaps(slot),
          )) {
        span++;
      }

      result.add(
        TimedSlot(
          event: slot.event,
          startMinute: slot.start,
          endMinute: slot.end,
          left: slot.column / columns,
          width: span / columns,
        ),
      );
    }

    cluster = [];
    clusterEnd = 0;
  }

  for (final slot in pending) {
    if (slot.start >= clusterEnd) flush();

    while (cluster.any(
      (other) => other.column == slot.column && other.overlaps(slot),
    )) {
      slot.column++;
    }

    cluster.add(slot);
    clusterEnd = math.max(clusterEnd, slot.end);
  }

  flush();
  return result;
}

class _Pending {
  final CalendarEvent event;
  final int start;
  final int end;
  int column = 0;

  _Pending(this.event, this.start, this.end);

  /// Etkinliğin yalnızca [day] gününe düşen bölümünü alır.
  factory _Pending.on(DateTime day, CalendarEvent event, int minimum) {
    final startsToday = Dates.isSameDay(event.start, day);
    final endsToday = Dates.isSameDay(event.end, day);

    final start = startsToday ? event.start.hour * 60 + event.start.minute : 0;
    final end = endsToday
        ? event.end.hour * 60 + event.end.minute
        : Duration.minutesPerDay;

    // Çok kısa etkinlikler okunabilsin diye en az [minimum] dakika
    // uzunluğunda çizilir; günün sonuna taşarsa yukarı kaydırılır.
    final visibleStart = math.min(start, Duration.minutesPerDay - minimum);

    return _Pending(event, visibleStart, math.max(end, visibleStart + minimum));
  }

  bool overlaps(_Pending other) => start < other.end && other.start < end;
}

/// Gün sütunları boyunca uzanan yatay şerit
/// (ay ızgarası ve "tüm gün" bölümü).
class LaneSegment {
  final CalendarEvent event;
  final int lane;
  final int startColumn;
  final int endColumn;

  /// Etkinlik gösterilen aralıktan önce başlıyor / sonra bitiyor.
  final bool continuesBefore;
  final bool continuesAfter;

  const LaneSegment({
    required this.event,
    required this.lane,
    required this.startColumn,
    required this.endColumn,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  bool covers(int column) => startColumn <= column && column <= endColumn;
}

/// Etkinlikleri [firstDay] gününden başlayan [columns] sütunluk bir
/// satırda, üst üste binmeyecek şekilde şeritlere dağıtır.
List<LaneSegment> layoutLanes(
  DateTime firstDay,
  int columns,
  Iterable<CalendarEvent> events,
) {
  final segments = <LaneSegment>[];

  // Her şeridin dolu olduğu son sütun.
  final laneEnds = <int>[];

  final candidates =
      [
          for (final event in events)
            (
              event: event,
              start: Dates.daysBetween(firstDay, event.firstDay),
              end: Dates.daysBetween(firstDay, event.lastDay),
            ),
        ].where((item) => item.start < columns && item.end >= 0).toList()
        ..sort((a, b) {
          final byStart = math.max(a.start, 0).compareTo(math.max(b.start, 0));
          if (byStart != 0) return byStart;

          final bySpan = (b.end - b.start).compareTo(a.end - a.start);
          return bySpan != 0 ? bySpan : CalendarEvent.compare(a.event, b.event);
        });

  for (final item in candidates) {
    final startColumn = math.max(item.start, 0);
    final endColumn = math.min(item.end, columns - 1);

    var lane = laneEnds.indexWhere((end) => end < startColumn);
    if (lane == -1) {
      lane = laneEnds.length;
      laneEnds.add(endColumn);
    } else {
      laneEnds[lane] = endColumn;
    }

    segments.add(
      LaneSegment(
        event: item.event,
        lane: lane,
        startColumn: startColumn,
        endColumn: endColumn,
        continuesBefore: item.start < 0,
        continuesAfter: item.end >= columns,
      ),
    );
  }

  return segments;
}

/// Kullanılan şerit sayısı.
int laneCount(List<LaneSegment> segments) => segments.isEmpty
    ? 0
    : segments.map((segment) => segment.lane).reduce(math.max) + 1;
