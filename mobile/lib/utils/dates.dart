import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Tarih hesapları ve Türkçe tarih/saat biçimlendirme.
///
/// Gün ekleme gibi işlemler [Duration] yerine takvim alanları üzerinden
/// yapılır; böylece yaz saati geçişlerinde gün kayması olmaz.
abstract final class Dates {
  static const locale = 'tr_TR';

  static const weekdayNames = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  static const _weekdayShortNames = [
    'Pzt',
    'Sal',
    'Çar',
    'Per',
    'Cum',
    'Cmt',
    'Paz',
  ];

  static final _monthYear = DateFormat('MMMM y', locale);
  static final _monthName = DateFormat('MMMM', locale);
  static final _monthShort = DateFormat('MMM', locale);
  static final _dayMonth = DateFormat('d MMMM', locale);
  static final _dayMonthWeekday = DateFormat('d MMMM EEEE', locale);
  static final _full = DateFormat('d MMMM y EEEE', locale);
  static final _medium = DateFormat('d MMM y', locale);
  static final _mediumWeekday = DateFormat('d MMM y, EEE', locale);
  static final _time = DateFormat('HH:mm', locale);

  /// Türkçe ay ve gün adlarını yükler; uygulama açılırken çağrılır.
  static Future<void> initialize() => initializeDateFormatting(locale);

  // ---------------------------------------------------------------
  // Hesaplar

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime today() => dateOnly(DateTime.now());

  static DateTime addDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static bool isToday(DateTime d) => isSameDay(d, DateTime.now());

  static bool isWeekend(DateTime d) => d.weekday >= DateTime.saturday;

  /// 1 Ocak 1970'ten bu yana geçen gün sayısı.
  static int dayNumber(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  static int daysBetween(DateTime from, DateTime to) =>
      dayNumber(to) - dayNumber(from);

  /// Ayların kesintisiz sıra numarası (sayfa indeksi ve önbellek anahtarı).
  static int monthIndex(DateTime d) => d.year * 12 + d.month - 1;

  static DateTime monthFromIndex(int index) =>
      DateTime(index ~/ 12, index % 12 + 1);

  static int daysInMonth(DateTime d) => DateTime(d.year, d.month + 1, 0).day;

  /// [day] gününü içeren haftanın ilk günü.
  static DateTime startOfWeek(DateTime day, int firstWeekday) {
    final offset = (day.weekday - firstWeekday + 7) % 7;
    return addDays(dateOnly(day), -offset);
  }

  /// Ay ızgarasındaki ilk hücre: ayın ilk gününün haftasının başı.
  static DateTime gridStart(DateTime month, int firstWeekday) =>
      startOfWeek(DateTime(month.year, month.month), firstWeekday);

  /// Ay ızgarasının satır (hafta) sayısı: 4, 5 veya 6.
  static int gridRows(DateTime month, int firstWeekday) {
    final first = DateTime(month.year, month.month);
    final leading = daysBetween(gridStart(month, firstWeekday), first);
    return (leading + daysInMonth(month) + 6) ~/ 7;
  }

  /// [day] gününü içeren haftanın numarası. Numarayı haftanın içindeki
  /// Perşembe belirler (ISO 8601); hafta Cumartesi veya Pazar başlasa da
  /// tüm görünümler aynı numarayı gösterir.
  static int weekNumber(DateTime day, int firstWeekday) {
    final thursday = addDays(
      startOfWeek(day, firstWeekday),
      (DateTime.thursday - firstWeekday + 7) % 7,
    );
    return daysBetween(DateTime(thursday.year), thursday) ~/ 7 + 1;
  }

  /// Dakikayı en yakın [step] katına yuvarlar.
  static int snapMinutes(num minutes, [int step = 15]) =>
      (minutes / step).round() * step;

  // ---------------------------------------------------------------
  // Biçimlendirme

  /// Pzt, Sal, Çar…
  static String weekdayShort(int weekday) => _weekdayShortNames[weekday - 1];

  /// Aralık 2026
  static String monthYear(DateTime d) => _monthYear.format(d);

  /// Aralık
  static String monthName(DateTime d) => _monthName.format(d);

  /// Ara
  static String monthShort(DateTime d) => _monthShort.format(d);

  /// 25 Aralık
  static String dayMonth(DateTime d) => _dayMonth.format(d);

  /// 25 Aralık Cuma
  static String dayMonthWeekday(DateTime d) => _dayMonthWeekday.format(d);

  /// 25 Aralık 2026 Cuma
  static String full(DateTime d) => _full.format(d);

  /// 25 Ara 2026
  static String medium(DateTime d) => _medium.format(d);

  /// 25 Ara 2026, Cum
  static String mediumWithWeekday(DateTime d) => _mediumWeekday.format(d);

  /// 14:30
  static String time(DateTime d) => _time.format(d);

  /// Günün başından itibaren dakikayı saate çevirir: 870 → 14:30
  static String minutesToTime(int minutes) {
    final hour = (minutes ~/ 60) % 24;
    final minute = minutes % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}';
  }

  /// Dün, Bugün, Yarın veya null.
  static String? relativeDay(DateTime d) =>
      switch (daysBetween(DateTime.now(), d)) {
        -1 => 'Dün',
        0 => 'Bugün',
        1 => 'Yarın',
        _ => null,
      };

  /// 45 dk, 1 sa 30 dk, 2 gün
  static String duration(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} dk';

    final days = d.inDays;
    final hours = d.inHours % 24;
    final minutes = d.inMinutes % 60;

    return [
      if (days > 0) '$days gün',
      if (hours > 0) '$hours sa',
      if (minutes > 0) '$minutes dk',
    ].join(' ');
  }
}
