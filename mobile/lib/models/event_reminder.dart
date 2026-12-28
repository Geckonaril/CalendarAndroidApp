import 'package:flutter/foundation.dart';

import '../utils/dates.dart';
import 'calendar_event.dart';

/// Etkinliğe ait hatırlatıcı kaydı.
@immutable
class EventReminder {
  final int id;

  /// Başlangıçtan kaç dakika önce. Tüm gün etkinliklerinde gün
  /// başlangıcına (00:00) göredir; eksi değer aynı günün içini
  /// gösterir (-540 = aynı gün 09:00).
  final int minutesBefore;

  /// Kapalı hatırlatıcı silinmez, yalnızca bildirim üretmez.
  final bool isEnabled;

  const EventReminder({
    required this.id,
    required this.minutesBefore,
    this.isEnabled = true,
  });

  factory EventReminder.fromJson(Map<String, dynamic> json) => EventReminder(
    id: json['id'] as int,
    minutesBefore: json['minutesBefore'] as int,
    isEnabled: json['isEnabled'] as bool? ?? true,
  );
}

/// Hatırlatıcının belirli bir anda gerçekleşecek hâli.
/// Tekrarlayan etkinliklerde her tekrar için ayrı nesne vardır.
@immutable
class ReminderOccurrence {
  final EventReminder reminder;
  final DateTime remindAt;
  final CalendarEvent event;

  const ReminderOccurrence({
    required this.reminder,
    required this.remindAt,
    required this.event,
  });

  factory ReminderOccurrence.fromJson(Map<String, dynamic> json) =>
      ReminderOccurrence(
        reminder: EventReminder(
          id: json['reminderId'] as int,
          minutesBefore: json['minutesBefore'] as int,
          isEnabled: json['isEnabled'] as bool,
        ),
        remindAt: DateTime.parse(json['remindAtUtc'] as String).toLocal(),
        event: CalendarEvent.fromJson(
          Map<String, dynamic>.from(json['event'] as Map),
        ),
      );
}

/// Hatırlatma zamanlarının ortak kuralları ve metinleri.
/// Sınırlar API ile aynıdır.
abstract final class ReminderTimes {
  static const maxPerEvent = 5;

  static const minutesPerDay = 24 * 60;

  /// En erken 4 hafta önce.
  static const maxMinutes = 28 * minutesPerDay;

  static const timedPresets = [0, 5, 10, 15, 30, 60, 120, 1440, 10080];

  /// Aynı gün, 1 gün, 2 gün ve 1 hafta önce; saat 09:00.
  static const allDayPresets = [-540, 900, 2340, 9540];

  static List<int> presets({required bool isAllDay}) =>
      isAllDay ? allDayPresets : timedPresets;

  /// "30 dakika önce", "Başladığında", "1 gün önce 09:00".
  static String label(int minutes, {required bool isAllDay}) {
    if (!isAllDay) {
      return minutes == 0 ? 'Başladığında' : '${_amount(minutes)} önce';
    }

    final (:days, :timeOfDay) = splitAllDay(minutes);
    final time = Dates.minutesToTime(timeOfDay);

    return days == 0
        ? 'Aynı gün $time'
        : '${_amount(days * minutesPerDay)} önce $time';
  }

  /// Tüm gün etkinliğinin hatırlatma zamanını gün ve saate ayırır.
  static ({int days, int timeOfDay}) splitAllDay(int minutes) {
    final days = (minutes / minutesPerDay).ceil();
    return (days: days, timeOfDay: days * minutesPerDay - minutes);
  }

  static int joinAllDay({required int days, required int timeOfDay}) =>
      days * minutesPerDay - timeOfDay;

  /// Tek birimle yazılabiliyorsa açık yazılır, yoksa "1 sa 30 dk".
  static String _amount(int minutes) {
    for (final (size, unit) in const [
      (7 * minutesPerDay, 'hafta'),
      (minutesPerDay, 'gün'),
      (60, 'saat'),
    ]) {
      if (minutes % size == 0) return '${minutes ~/ size} $unit';
    }
    return minutes < 60
        ? '$minutes dakika'
        : Dates.duration(Duration(minutes: minutes));
  }
}
