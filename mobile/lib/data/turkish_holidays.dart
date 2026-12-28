import '../models/calendar_event.dart';
import '../utils/dates.dart';

/// Türkiye'nin resmî tatilleri (2429 sayılı Kanun).
///
/// Dini bayramların 2027–2032 tarihleri Diyanet İşleri Başkanlığı'nın
/// yayımladığı dini günler listelerinden alınmıştır
/// (vakithesaplama.diyanet.gov.tr). Listede olmayan yıllarda yalnızca
/// sabit tarihli tatiller gösterilir; tahmini tarih üretilmez.
abstract final class TurkishHolidays {
  static const calendarName = 'Resmî tatiller';
  static const colorHex = '#D1493F';

  /// Ramazan Bayramı'nın 1. günü: yıl → (ay, gün). Bayram 3 gündür.
  static const ramadanFeast = {
    2024: (4, 10),
    2025: (3, 30),
    2026: (3, 20),
    2027: (3, 9),
    2028: (2, 26),
    2029: (2, 14),
    2030: (2, 4),
    2031: (1, 24),
    2032: (1, 14),
  };

  /// Kurban Bayramı'nın 1. günü: yıl → (ay, gün). Bayram 4 gündür.
  static const sacrificeFeast = {
    2024: (6, 16),
    2025: (6, 6),
    2026: (5, 27),
    2027: (5, 16),
    2028: (5, 5),
    2029: (4, 24),
    2030: (4, 13),
    2031: (4, 2),
    2032: (3, 22),
  };

  static final Map<int, List<CalendarEvent>> _cache = {};

  /// Verilen günlerin (her ikisi de dahil) arasına düşen tatiller.
  static List<CalendarEvent> between(DateTime from, DateTime to) => [
    for (var year = from.year; year <= to.year; year++)
      ...forYear(year).where(
        (holiday) =>
            !holiday.firstDay.isAfter(Dates.dateOnly(to)) &&
            !holiday.lastDay.isBefore(Dates.dateOnly(from)),
      ),
  ];

  static List<CalendarEvent> forYear(int year) =>
      _cache.putIfAbsent(year, () => _build(year));

  static List<CalendarEvent> _build(int year) {
    final holidays = [
      _holiday('Yılbaşı', DateTime(year, 1, 1)),
      _holiday('Ulusal Egemenlik ve Çocuk Bayramı', DateTime(year, 4, 23)),
      _holiday('Emek ve Dayanışma Günü', DateTime(year, 5, 1)),
      _holiday(
        "Atatürk'ü Anma, Gençlik ve Spor Bayramı",
        DateTime(year, 5, 19),
      ),
      _holiday('Demokrasi ve Millî Birlik Günü', DateTime(year, 7, 15)),
      _holiday('Zafer Bayramı', DateTime(year, 8, 30)),
      _holiday(
        'Cumhuriyet Bayramı arifesi',
        DateTime(year, 10, 28),
        note: _halfDay,
      ),
      _holiday('Cumhuriyet Bayramı', DateTime(year, 10, 29)),
      ..._feast('Ramazan Bayramı', year, ramadanFeast[year], days: 3),
      ..._feast('Kurban Bayramı', year, sacrificeFeast[year], days: 4),
    ];

    return holidays..sort((a, b) => a.start.compareTo(b.start));
  }

  static const _halfDay = 'Öğleden sonra · Yarım gün';

  static List<CalendarEvent> _feast(
    String name,
    int year,
    (int, int)? firstDay, {
    required int days,
  }) {
    if (firstDay == null) return const [];

    final start = DateTime(year, firstDay.$1, firstDay.$2);

    return [
      _holiday('$name arifesi', Dates.addDays(start, -1), note: _halfDay),
      _holiday(name, start, days: days),
    ];
  }

  static CalendarEvent _holiday(
    String title,
    DateTime start, {
    int days = 1,
    String? note,
  }) {
    final last = Dates.addDays(start, days - 1);

    return CalendarEvent(
      title: title,
      description: note,
      start: start,
      end: DateTime(last.year, last.month, last.day, 23, 59),
      isAllDay: true,
      calendarName: calendarName,
      calendarColorHex: colorHex,
      isHoliday: true,
    );
  }
}
