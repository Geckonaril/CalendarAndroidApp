import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/models/calendar_event.dart';
import 'package:takvim_mobile/utils/event_layout.dart';

void main() {
  final day = DateTime(2027, 1, 4); // Pazartesi

  CalendarEvent timed(String title, int from, int to) => CalendarEvent(
    title: title,
    start: DateTime(2027, 1, 4, 0, from),
    end: DateTime(2027, 1, 4, 0, to),
  );

  CalendarEvent allDay(String title, int firstDay, [int? lastDay]) =>
      CalendarEvent(
        title: title,
        start: DateTime(2027, 1, firstDay),
        end: DateTime(2027, 1, lastDay ?? firstDay, 23, 59),
        isAllDay: true,
      );

  group('Saat ızgarası yerleşimi', () {
    Map<String, TimedSlot> layout(List<CalendarEvent> events) => {
      for (final slot in layoutTimedEvents(day, events)) slot.event.title: slot,
    };

    test('çakışmayan etkinlikler tüm genişliği kullanır', () {
      final slots = layout([timed('a', 540, 600), timed('b', 600, 660)]);

      expect(slots['a']!.width, 1);
      expect(slots['b']!.width, 1);
    });

    test('çakışan etkinlikler yan yana dizilir', () {
      final slots = layout([timed('a', 540, 660), timed('b', 570, 630)]);

      expect(slots['a']!.left, 0);
      expect(slots['a']!.width, 0.5);
      expect(slots['b']!.left, 0.5);
      expect(slots['b']!.width, 0.5);
    });

    test('sağındaki sütun boşalan etkinlik genişler', () {
      final slots = layout([
        timed('uzun', 540, 720),
        timed('b', 540, 600),
        timed('c', 540, 600),
        timed('d', 630, 690),
      ]);

      expect(slots['b']!.width, closeTo(1 / 3, 0.001));
      expect(slots['d']!.left, closeTo(1 / 3, 0.001));
      expect(slots['d']!.width, closeTo(2 / 3, 0.001));
    });

    test('hiçbir etkinlik diğerinin üstüne binmez', () {
      final slots = layoutTimedEvents(day, [
        for (var i = 0; i < 24; i++)
          timed('$i', (i * 37) % 600, (i * 37) % 600 + 30 + (i * 53) % 180),
      ]);

      for (final a in slots) {
        expect(a.left + a.width, lessThanOrEqualTo(1.0001));

        for (final b in slots) {
          if (identical(a, b)) continue;
          final sameTime =
              a.startMinute < b.endMinute && b.startMinute < a.endMinute;
          final sameSpace =
              a.left < b.left + b.width - 0.0001 &&
              b.left < a.left + a.width - 0.0001;
          expect(sameTime && sameSpace, isFalse);
        }
      }
    });

    test('kısa etkinlik en az yarım saat yer kaplar', () {
      final slot = layoutTimedEvents(day, [timed('kısa', 540, 545)]).single;

      expect(slot.endMinute - slot.startMinute, 30);
    });

    test('günün sonundaki kısa etkinlik ızgaradan taşmaz', () {
      final slot = layoutTimedEvents(day, [timed('geç', 1435, 1439)]).single;

      expect(slot.startMinute, 1410);
      expect(slot.endMinute, 1440);
    });

    test('gece yarısını geçen etkinlik gün gün bölünür', () {
      final night = CalendarEvent(
        title: 'gece',
        start: DateTime(2027, 1, 4, 22),
        end: DateTime(2027, 1, 5, 1),
      );

      final first = layoutTimedEvents(day, [night]).single;
      final second = layoutTimedEvents(DateTime(2027, 1, 5), [night]).single;

      expect((first.startMinute, first.endMinute), (1320, 1440));
      expect((second.startMinute, second.endMinute), (0, 60));
    });
  });

  group('Şerit yerleşimi', () {
    Map<String, LaneSegment> layout(List<CalendarEvent> events) => {
      for (final segment in layoutLanes(day, 7, events))
        segment.event.title: segment,
    };

    test('uzun etkinlik üstte, çakışan etkinlik alt şeritte', () {
      final segments = layout([allDay('tek', 5), allDay('gezi', 4, 7)]);

      expect(segments['gezi']!.lane, 0);
      expect(
        (segments['gezi']!.startColumn, segments['gezi']!.endColumn),
        (0, 3),
      );
      expect(segments['tek']!.lane, 1);
    });

    test('şerit boşalınca yeniden kullanılır', () {
      final segments = layout([allDay('a', 4, 5), allDay('b', 6, 7)]);

      expect(segments['a']!.lane, 0);
      expect(segments['b']!.lane, 0);
      expect(laneCount(segments.values.toList()), 1);
    });

    test('haftadan taşan uçlar işaretlenir', () {
      final segments = layout([allDay('uzun', 1, 20), allDay('dışarıda', 12)]);

      expect(segments['uzun']!.continuesBefore, isTrue);
      expect(segments['uzun']!.continuesAfter, isTrue);
      expect(segments['uzun']!.endColumn, 6);
      expect(segments.containsKey('dışarıda'), isFalse);
    });
  });
}
