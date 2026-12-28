import 'package:flutter/foundation.dart';

import '../utils/dates.dart';
import 'event_reminder.dart';
import 'recurrence_rule.dart';

/// Tekrarlayan etkinliklerde değişikliğin kapsamı.
enum EventScope {
  single('This'),
  following('Following'),
  all('All');

  const EventScope(this.apiName);

  final String apiName;
}

/// Takvimde gösterilen tek bir etkinlik (tekrarlayan serilerde
/// serinin tek bir tekrarı).
///
/// Tarihler uygulama içinde yerel saatle tutulur,
/// API'ye gönderilirken UTC'ye çevrilir.
@immutable
class CalendarEvent {
  final int? id;
  final String title;
  final String? description;
  final String? location;
  final DateTime start;
  final DateTime end;
  final bool isAllDay;

  /// Etkinliğe özel renk; boşsa kategori veya takvim rengi kullanılır.
  final String? colorHex;

  final int? calendarId;
  final String? calendarName;
  final String? calendarColorHex;

  final int? categoryId;
  final String? categoryName;
  final String? categoryColorHex;
  final String? categoryIconKey;

  final RecurrenceRule? recurrence;

  /// Tekrarın API'deki anahtarı ("2026-12-25"). Olduğu gibi geri gönderilir.
  final String? occurrenceDate;

  /// API'de kayıtlı hatırlatıcılar; başlangıca yakın olan önce.
  final List<EventReminder> reminders;

  /// Yerleşik resmî tatil takvimine ait, değiştirilemeyen kayıt.
  final bool isHoliday;

  const CalendarEvent({
    this.id,
    required this.title,
    this.description,
    this.location,
    required this.start,
    required this.end,
    this.isAllDay = false,
    this.colorHex,
    this.calendarId,
    this.calendarName,
    this.calendarColorHex,
    this.categoryId,
    this.categoryName,
    this.categoryColorHex,
    this.categoryIconKey,
    this.recurrence,
    this.occurrenceDate,
    this.reminders = const [],
    this.isHoliday = false,
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    final recurrence = json['recurrence'] as Map<String, dynamic>?;

    return CalendarEvent(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String?,
      location: json['location'] as String?,
      start: DateTime.parse(json['startAtUtc'] as String).toLocal(),
      end: DateTime.parse(json['endAtUtc'] as String).toLocal(),
      isAllDay: json['isAllDay'] as bool? ?? false,
      colorHex: json['colorHex'] as String?,
      calendarId: json['calendarId'] as int?,
      calendarName: json['calendarName'] as String?,
      calendarColorHex: json['calendarColorHex'] as String?,
      categoryId: json['categoryId'] as int?,
      categoryName: json['categoryName'] as String?,
      categoryColorHex: json['categoryColorHex'] as String?,
      categoryIconKey: json['categoryIconKey'] as String?,
      recurrence: recurrence == null
          ? null
          : RecurrenceRule.fromJson(recurrence),
      occurrenceDate: json['occurrenceDate'] as String?,
      reminders: [
        for (final item in json['reminders'] as List<dynamic>? ?? const [])
          EventReminder.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );
  }

  /// [reminders] verilmezse API mevcut hatırlatıcıları korur.
  Map<String, dynamic> toRequestJson({List<int>? reminders}) => {
    'title': title,
    'description': description,
    'location': location,
    'startAtUtc': start.toUtc().toIso8601String(),
    'endAtUtc': end.toUtc().toIso8601String(),
    'isAllDay': isAllDay,
    'colorHex': colorHex,
    'calendarId': calendarId,
    'categoryId': categoryId,
    'recurrence': recurrence?.toJson(),
    'reminders': ?reminders,
  };

  /// Etkinliği yeni saatlere taşır. Haftalık tekrarda seçili gün de kayar.
  CalendarEvent moveTo(DateTime newStart, DateTime newEnd) => CalendarEvent(
    id: id,
    title: title,
    description: description,
    location: location,
    start: newStart,
    end: newEnd,
    isAllDay: isAllDay,
    colorHex: colorHex,
    calendarId: calendarId,
    calendarName: calendarName,
    calendarColorHex: calendarColorHex,
    categoryId: categoryId,
    categoryName: categoryName,
    categoryColorHex: categoryColorHex,
    categoryIconKey: categoryIconKey,
    recurrence: recurrence?.moveStart(start, newStart),
    occurrenceDate: occurrenceDate,
    reminders: reminders,
    isHoliday: isHoliday,
  );

  bool get isRecurring => recurrence != null;

  /// Bildirim üretecek hatırlatıcısı var mı?
  bool get hasActiveReminder => reminders.any((r) => r.isEnabled);

  /// Aynı serinin tekrarlarını da birbirinden ayıran anahtar.
  String get key => '${id ?? title}@${start.millisecondsSinceEpoch}';

  /// Geçerli renk: etkinlik → kategori → takvim.
  String? get effectiveColorHex =>
      colorHex ?? categoryColorHex ?? calendarColorHex;

  Duration get duration => end.difference(start);

  DateTime get firstDay => Dates.dateOnly(start);

  /// Etkinliğin göründüğü son gün. Tam gece yarısı biten
  /// etkinlik ertesi güne taşmaz.
  DateTime get lastDay {
    if (!end.isAfter(start)) return firstDay;

    final day = Dates.dateOnly(end);
    return day == end ? Dates.addDays(day, -1) : day;
  }

  bool get isMultiDay => firstDay != lastDay;

  /// Saat ızgarasında değil, üstteki "tüm gün" şeridinde gösterilir.
  bool get belongsToAllDayRow => isAllDay || duration.inHours >= 24;

  bool occursOn(DateTime day) {
    final date = Dates.dateOnly(day);
    return !date.isBefore(firstDay) && !date.isAfter(lastDay);
  }

  bool get isPast => end.isBefore(DateTime.now());

  /// Belirli bir gün için liste satırındaki saat metni.
  /// Birden çok güne yayılan etkinliklerde o güne düşen kısım yazılır.
  String timeLabelOn(DateTime day) {
    if (_holidayNote case final note?) return note;

    if (isAllDay) {
      if (!isMultiDay) return 'Tüm gün';

      final total = Dates.daysBetween(firstDay, lastDay) + 1;
      final current = Dates.daysBetween(firstDay, day) + 1;
      return 'Tüm gün · $current. gün / $total';
    }

    if (!isMultiDay) return _timeRange;
    if (Dates.isSameDay(day, firstDay)) {
      return '${Dates.time(start)} – ${Dates.dayMonth(end)}';
    }
    if (Dates.isSameDay(day, lastDay)) return '${Dates.time(end)} bitiyor';

    return 'Tüm gün';
  }

  /// Ayrıntı ekranındaki tam zaman metni (en fazla iki satır).
  List<String> get scheduleLines {
    if (_holidayNote case final note?) return [Dates.full(start), note];

    if (isAllDay) {
      return isMultiDay
          ? [
              '${Dates.dayMonthWeekday(start)} –',
              '${Dates.full(lastDay)} · Tüm gün',
            ]
          : [Dates.full(start), 'Tüm gün'];
    }

    if (!isMultiDay) {
      return [
        Dates.full(start),
        end.isAfter(start)
            ? '$_timeRange · ${Dates.duration(duration)}'
            : Dates.time(start),
      ];
    }

    return [
      '${Dates.dayMonthWeekday(start)}, ${Dates.time(start)} –',
      '${Dates.full(end)}, ${Dates.time(end)}',
    ];
  }

  /// Arife gibi yarım günlük tatillerde "tüm gün" yerine yazılan açıklama.
  String? get _holidayNote => isHoliday ? description : null;

  String get _timeRange => end.isAfter(start)
      ? '${Dates.time(start)} – ${Dates.time(end)}'
      : Dates.time(start);

  /// Liste sıralaması: önce tüm gün, sonra başlangıç saati.
  static int compare(CalendarEvent a, CalendarEvent b) {
    if (a.isHoliday != b.isHoliday) return a.isHoliday ? -1 : 1;
    if (a.belongsToAllDayRow != b.belongsToAllDayRow) {
      return a.belongsToAllDayRow ? -1 : 1;
    }

    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;

    final byEnd = b.end.compareTo(a.end);
    return byEnd != 0 ? byEnd : a.title.compareTo(b.title);
  }
}
