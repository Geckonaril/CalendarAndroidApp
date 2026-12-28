import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/data/turkish_holidays.dart';
import 'package:takvim_mobile/models/app_user.dart';
import 'package:takvim_mobile/models/calendar_event.dart';
import 'package:takvim_mobile/models/recurrence_rule.dart';
import 'package:takvim_mobile/utils/dates.dart';

void main() {
  setUpAll(Dates.initialize);

  CalendarEvent event(DateTime start, DateTime end, {bool isAllDay = false}) =>
      CalendarEvent(title: 'Test', start: start, end: end, isAllDay: isAllDay);

  group('Dates', () {
    test('ay ızgarası haftanın ilk gününe göre hizalanır', () {
      // 1 Aralık 2026 Salı
      final december = DateTime(2026, 12);

      expect(
        Dates.gridStart(december, DateTime.monday),
        DateTime(2026, 11, 30),
      );
      expect(
        Dates.gridStart(december, DateTime.sunday),
        DateTime(2026, 11, 29),
      );
      expect(Dates.gridRows(december, DateTime.monday), 5);
      // 1 Şubat 2027 Pazartesi: 28 gün tam 4 hafta.
      expect(Dates.gridRows(DateTime(2027, 2), DateTime.monday), 4);
      // 1 Mayıs 2027 Cumartesi
      expect(Dates.gridRows(DateTime(2027, 5), DateTime.monday), 6);
    });

    test('hafta numarası ISO 8601 kuralına uyar', () {
      int weekOf(DateTime day) => Dates.weekNumber(day, DateTime.monday);

      expect(weekOf(DateTime(2026, 12, 25)), 52);
      expect(weekOf(DateTime(2026, 12, 31)), 53);
      expect(weekOf(DateTime(2027)), 53);
      expect(weekOf(DateTime(2027, 1, 4)), 1);

      // Pazar başlayan haftada 27 Aralık, izleyen günlerle aynı haftadadır.
      expect(Dates.weekNumber(DateTime(2026, 12, 27), DateTime.sunday), 53);
      expect(Dates.weekNumber(DateTime(2027, 1, 2), DateTime.sunday), 53);
    });

    test('gün hesapları ay ve yıl sınırlarını geçer', () {
      expect(Dates.addDays(DateTime(2026, 12, 31), 1), DateTime(2027));
      expect(
        Dates.daysBetween(DateTime(2026, 12, 25), DateTime(2027, 1, 1)),
        7,
      );
      expect(
        Dates.monthFromIndex(Dates.monthIndex(DateTime(2027, 1, 15))),
        DateTime(2027),
      );
    });

    test('Türkçe biçimler', () {
      final day = DateTime(2026, 12, 25, 9, 5);

      expect(Dates.monthYear(day), 'Aralık 2026');
      expect(Dates.full(day), '25 Aralık 2026 Cuma');
      expect(Dates.time(day), '09:05');
      expect(Dates.minutesToTime(870), '14:30');
      expect(Dates.duration(const Duration(minutes: 90)), '1 sa 30 dk');
      expect(Dates.duration(const Duration(hours: 49)), '2 gün 1 sa');
    });
  });

  group('CalendarEvent', () {
    test('JSON dönüşümünde saatler UTC olarak gönderilir', () {
      final parsed = CalendarEvent.fromJson({
        'id': 7,
        'title': 'Ders',
        'startAtUtc': '2026-12-28T06:00:00Z',
        'endAtUtc': '2026-12-28T08:50:00Z',
        'isAllDay': false,
        'calendarId': 2,
        'calendarColorHex': '#2A8FA8',
        'recurrence': {
          'frequency': 'Weekly',
          'interval': 1,
          'weekdays': [1, 3],
          'until': '2027-01-31',
        },
        'occurrenceDate': '2026-12-28',
      });

      expect(parsed.start.isUtc, isFalse);
      expect(parsed.occurrenceDate, '2026-12-28');

      final json = parsed.toRequestJson();
      expect(json['startAtUtc'], '2026-12-28T06:00:00.000Z');
      expect(json['recurrence'], {
        'frequency': 'Weekly',
        'interval': 1,
        'weekdays': [1, 3],
        'until': '2027-01-31',
      });
    });

    test('gece yarısı biten etkinlik ertesi güne taşmaz', () {
      final late = event(DateTime(2027, 1, 5, 23), DateTime(2027, 1, 6));

      expect(late.occursOn(DateTime(2027, 1, 5)), isTrue);
      expect(late.occursOn(DateTime(2027, 1, 6)), isFalse);
      expect(late.isMultiDay, isFalse);
    });

    test('gece yarısını geçen etkinlik iki günde de görünür', () {
      final night = event(DateTime(2027, 1, 5, 22), DateTime(2027, 1, 6, 1));

      expect(night.occursOn(DateTime(2027, 1, 6)), isTrue);
      expect(night.belongsToAllDayRow, isFalse);
      expect(night.timeLabelOn(DateTime(2027, 1, 5)), '22:00 – 6 Ocak');
      expect(night.timeLabelOn(DateTime(2027, 1, 6)), '01:00 bitiyor');
    });

    test('renk sırası: etkinlik, kategori, takvim', () {
      CalendarEvent colored({String? own, String? category}) => CalendarEvent(
        title: 'Renk',
        start: DateTime(2027),
        end: DateTime(2027),
        colorHex: own,
        categoryColorHex: category,
        calendarColorHex: '#333333',
      );

      expect(
        colored(own: '#111111', category: '#222222').effectiveColorHex,
        '#111111',
      );
      expect(colored(category: '#222222').effectiveColorHex, '#222222');
      expect(colored().effectiveColorHex, '#333333');
    });

    test('taşınan haftalık etkinliğin tekrar günü de değişir', () {
      final wednesday = DateTime(2027, 3, 3, 9);
      final weekly = CalendarEvent(
        title: 'Haftalık',
        start: wednesday,
        end: wednesday.add(const Duration(hours: 1)),
        recurrence: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          weekdays: {1, 3},
        ),
      );

      final moved = weekly.moveTo(
        DateTime(2027, 3, 4, 9),
        DateTime(2027, 3, 4, 10),
      );
      expect(moved.recurrence!.weekdays, {1, 4});
    });
  });

  group('RecurrenceRule', () {
    // 25 Aralık 2026 Cuma
    final friday = DateTime(2026, 12, 25);

    String describe(
      RecurrenceFrequency frequency, {
      int interval = 1,
      Set<int> weekdays = const {},
      DateTime? until,
      DateTime? start,
    }) => RecurrenceRule(
      frequency: frequency,
      interval: interval,
      weekdays: weekdays,
      until: until,
    ).describe(start ?? friday);

    test('kurallar okunur Türkçeyle anlatılır', () {
      expect(describe(RecurrenceFrequency.daily), 'Her gün');
      expect(describe(RecurrenceFrequency.daily, interval: 3), '3 günde bir');
      expect(
        describe(RecurrenceFrequency.weekly, weekdays: {5}),
        'Her hafta Cuma',
      );
      expect(
        describe(RecurrenceFrequency.weekly, interval: 2, weekdays: {1, 5}),
        '2 haftada bir Pzt, Cum',
      );
      expect(
        describe(RecurrenceFrequency.weekly, weekdays: {1, 2, 3, 4, 5}),
        'Hafta içi her gün',
      );
      expect(describe(RecurrenceFrequency.monthly), "Her ayın 25'inde");
      expect(describe(RecurrenceFrequency.yearly), 'Her yıl 25 Aralık');
      expect(
        describe(RecurrenceFrequency.daily, until: DateTime(2027, 1, 31)),
        'Her gün · Bitiş: 31 Oca 2027',
      );
    });

    test('gün ekleri doğru yazılır', () {
      String monthly(int day) =>
          describe(RecurrenceFrequency.monthly, start: DateTime(2027, 1, day));

      expect(monthly(3), "Her ayın 3'ünde");
      expect(monthly(6), "Her ayın 6'sında");
      expect(monthly(9), "Her ayın 9'unda");
      expect(monthly(10), "Her ayın 10'unda");
      expect(monthly(20), "Her ayın 20'sinde");
      expect(monthly(30), "Her ayın 30'unda");
    });
  });

  group('Resmî tatiller', () {
    test("bayram tarihleri Diyanet'in ilan ettiği günlere denk gelir", () {
      // Yıl → Ramazan ve Kurban Bayramı'nın 1. gününün haftanın günü.
      // (vakithesaplama.diyanet.gov.tr, 2027–2032 dini günler listeleri)
      const weekdays = {
        2027: (DateTime.tuesday, DateTime.sunday),
        2028: (DateTime.saturday, DateTime.friday),
        2029: (DateTime.wednesday, DateTime.tuesday),
        2030: (DateTime.monday, DateTime.saturday),
        2031: (DateTime.friday, DateTime.wednesday),
        2032: (DateTime.wednesday, DateTime.monday),
      };

      for (final MapEntry(key: year, value: (ramadan, sacrifice))
          in weekdays.entries) {
        final holidays = TurkishHolidays.forYear(year);
        DateTime startOf(String name) =>
            holidays.firstWhere((h) => h.title == name).start;

        expect(startOf('Ramazan Bayramı').weekday, ramadan, reason: '$year');
        expect(startOf('Kurban Bayramı').weekday, sacrifice, reason: '$year');
      }
    });

    test('bayramlar doğru sayıda gün sürer', () {
      final holidays = TurkishHolidays.forYear(2027);
      final ramadan = holidays.firstWhere((h) => h.title == 'Ramazan Bayramı');
      final sacrifice = holidays.firstWhere((h) => h.title == 'Kurban Bayramı');

      expect(ramadan.lastDay, DateTime(2027, 3, 11));
      expect(sacrifice.lastDay, DateTime(2027, 5, 19));
    });

    test('arife günleri yarım gün olarak gösterilir', () {
      final eve = TurkishHolidays.forYear(2027)
          .firstWhere((h) => h.title == 'Ramazan Bayramı arifesi');

      expect(eve.start, DateTime(2027, 3, 8));
      expect(eve.timeLabelOn(eve.start), 'Öğleden sonra · Yarım gün');
      expect(eve.scheduleLines.last, 'Öğleden sonra · Yarım gün');
    });

    test('tarihi ilan edilmemiş yıllarda yalnızca sabit tatiller vardır', () {
      final titles = TurkishHolidays.forYear(2040).map((h) => h.title);

      expect(titles, contains('Cumhuriyet Bayramı'));
      expect(titles, isNot(contains('Ramazan Bayramı')));
    });

    test('aralık sorgusu yıl sınırını geçer', () {
      final holidays = TurkishHolidays.between(
        DateTime(2026, 12, 30),
        DateTime(2027, 1, 2),
      );

      expect(holidays.map((h) => h.title), ['Yılbaşı']);
    });
  });

  test('kullanıcı baş harfleri Türkçe kurala göre büyütülür', () {
    AppUser user(String name) => AppUser(id: 1, name: name, email: '');

    expect(user('Deniz Su Yılmaz').initials, 'DY');
    expect(user('ipek').initials, 'İ');
  });
}
