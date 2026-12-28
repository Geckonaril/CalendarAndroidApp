import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/models/calendar_event.dart';
import 'package:takvim_mobile/models/event_query.dart';
import 'package:takvim_mobile/models/event_reminder.dart';
import 'package:takvim_mobile/notifications/reminder_notification.dart';
import 'package:takvim_mobile/utils/dates.dart';

void main() {
  setUpAll(Dates.initialize);

  final now = DateTime(2027, 1, 11, 12); // Pazartesi

  CalendarEvent event(
    DateTime start, {
    Duration duration = const Duration(hours: 1),
    String? location,
    bool isAllDay = false,
  }) => CalendarEvent(
    id: 7,
    title: 'Vize',
    location: location,
    start: start,
    end: start.add(duration),
    isAllDay: isAllDay,
    occurrenceDate: '2027-01-12',
  );

  ReminderOccurrence occurrence(
    CalendarEvent event,
    int minutes, {
    int id = 1,
    bool isEnabled = true,
  }) => ReminderOccurrence(
    reminder: EventReminder(
      id: id,
      minutesBefore: minutes,
      isEnabled: isEnabled,
    ),
    remindAt: event.start.subtract(Duration(minutes: minutes)),
    event: event,
  );

  List<ReminderNotification> plan(List<ReminderOccurrence> occurrences) =>
      ReminderNotification.plan(occurrences, userId: 1, now: now);

  group('Hatırlatma metinleri', () {
    test('saatli etkinlik', () {
      String label(int minutes) =>
          ReminderTimes.label(minutes, isAllDay: false);

      expect(label(0), 'Başladığında');
      expect(label(30), '30 dakika önce');
      expect(label(60), '1 saat önce');
      expect(label(90), '1 sa 30 dk önce');
      expect(label(1440), '1 gün önce');
      expect(label(10080), '1 hafta önce');
    });

    test('tüm gün etkinliği gün ve saatle yazılır', () {
      String label(int minutes) => ReminderTimes.label(minutes, isAllDay: true);

      expect(label(-540), 'Aynı gün 09:00');
      expect(label(900), '1 gün önce 09:00');
      expect(label(9540), '1 hafta önce 09:00');
      expect(label(0), 'Aynı gün 00:00');
      expect(label(1440), '1 gün önce 00:00');
    });

    test('gün ve saat dakikaya çevrilip geri döner', () {
      for (final (days, time) in [(0, 540), (1, 0), (3, 1439), (28, 1)]) {
        final minutes = ReminderTimes.joinAllDay(days: days, timeOfDay: time);
        expect(ReminderTimes.splitAllDay(minutes), (
          days: days,
          timeOfDay: time,
        ));
      }
    });
  });

  group('Bildirimlerin kurulması', () {
    test('kapalı ve zamanı geçmiş hatırlatmalar kurulmaz', () {
      final start = DateTime(2027, 1, 12, 14);

      final result = plan([
        occurrence(event(start), 30),
        occurrence(event(start), 60, id: 2, isEnabled: false),
        occurrence(event(DateTime(2027, 1, 11, 12, 10)), 30, id: 3),
      ]);

      expect(result.single.at, DateTime(2027, 1, 12, 13, 30));
    });

    test('en yakın olanlar alınır, sınır aşılmaz', () {
      final result = plan([
        for (var i = 250; i > 0; i--)
          occurrence(event(now.add(Duration(hours: i))), 0, id: i),
      ]);

      expect(result, hasLength(ReminderNotification.maxScheduled));
      expect(result.first.at, now.add(const Duration(hours: 1)));
      expect(result.map((n) => n.id).toSet(), hasLength(result.length));
    });

    test('aynı hatırlatma hep aynı numarayı alır', () {
      final item = occurrence(event(DateTime(2027, 1, 12, 14)), 30);

      expect(plan([item]).single.id, plan([item]).single.id);
      expect(plan([item]).single.id, inInclusiveRange(0, 0x7fffffff));
    });

    test('metindeki gün bildirimin geleceği güne göredir', () {
      final start = DateTime(2027, 1, 12, 14);
      String body(CalendarEvent e, int minutes) =>
          plan([occurrence(e, minutes)]).single.body;

      expect(
        body(event(start, location: 'Amfi 3'), 30),
        'Bugün, 14:00 – 15:00 · Amfi 3',
      );
      expect(body(event(start), 24 * 60), 'Yarın, 14:00 – 15:00');
      expect(
        body(event(DateTime(2027, 1, 20, 14)), 3 * 24 * 60),
        '20 Ocak Çarşamba, 14:00 – 15:00',
      );
      expect(
        body(event(DateTime(2027, 1, 12), isAllDay: true), -540),
        'Bugün, Tüm gün',
      );
    });

    test('bildirim verisi saklanıp geri okunur', () {
      final original = plan([occurrence(event(DateTime(2027, 1, 12, 14)), 30)])
          .single;
      final snoozed = original.snoozeUntil(DateTime(2027, 1, 12, 13, 40));
      final decoded = ReminderNotification.decode(
        snoozed.id,
        snoozed.encode(),
      )!;

      expect(decoded.at, DateTime(2027, 1, 12, 13, 40));
      expect(decoded.target, (eventId: 7, occurrenceDate: '2027-01-12'));
      expect(decoded.isSnoozed, isTrue);
      expect(decoded.encode(), snoozed.encode());

      expect(ReminderNotification.decode(1, null), isNull);
      expect(ReminderNotification.decode(1, 'bozuk'), isNull);
    });
  });

  group('Arama ölçütleri', () {
    test('yalnızca seçilenler gönderilir', () {
      expect(const EventQuery(text: '  ').toParameters(), {
        'period': 'Upcoming',
      });
    });

    test('son gün aralığa dahildir', () {
      final day = DateTime(2027, 1, 31);
      final parameters = const EventQuery()
          .copyWith(
            text: ' vize ',
            days: () => (day, day),
            calendarIds: {1, 2},
            hasReminder: true,
          )
          .toParameters();

      expect(parameters['q'], 'vize');
      expect(parameters['calendarId'], ['1', '2']);
      expect(parameters['hasReminder'], 'true');
      expect(
        DateTime.parse(parameters['from']! as String).toLocal(),
        DateTime(2027, 1, 31),
      );
      expect(
        DateTime.parse(parameters['to']! as String).toLocal(),
        DateTime(2027, 2),
      );
    });
  });
}
