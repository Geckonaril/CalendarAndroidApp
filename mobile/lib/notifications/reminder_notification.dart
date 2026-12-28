import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/calendar_event.dart';
import '../models/event_reminder.dart';
import '../utils/dates.dart';

/// Bildirime dokunulduğunda açılacak etkinlik.
typedef NotificationTarget = ({int eventId, String? occurrenceDate});

/// Telefonda kurulacak tek bir bildirim: ne zaman, hangi metinle.
@immutable
class ReminderNotification {
  /// Android'in kabul ettiği en büyük kurulu alarm sayısının altında
  /// kalmak için (Samsung cihazlarda sınır 500'dür).
  static const maxScheduled = 200;

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final NotificationTarget target;

  /// Bildirimin ait olduğu kullanıcı.
  final int userId;

  /// "Ertele" ile yeniden kurulmuş mu? Ertelenen bildirimler
  /// API'deki listede yer almaz, eşitleme sırasında korunur.
  final bool isSnoozed;

  const ReminderNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.target,
    required this.userId,
    this.isSnoozed = false,
  });

  /// Açık ve zamanı gelmemiş hatırlatmaları bildirimlere çevirir;
  /// en yakın [maxScheduled] tanesi alınır.
  static List<ReminderNotification> plan(
    Iterable<ReminderOccurrence> occurrences, {
    required int userId,
    required DateTime now,
  }) {
    final upcoming = occurrences
        .where((o) => o.reminder.isEnabled && o.remindAt.isAfter(now))
        .toList();
    upcoming.sort((a, b) => a.remindAt.compareTo(b.remindAt));

    return [
      for (final occurrence in upcoming.take(maxScheduled))
        ReminderNotification(
          id: _idOf(occurrence),
          at: occurrence.remindAt,
          title: occurrence.event.title,
          body: describe(occurrence.event, occurrence.remindAt),
          target: (
            eventId: occurrence.event.id!,
            occurrenceDate: occurrence.event.occurrenceDate,
          ),
          userId: userId,
        ),
    ];
  }

  /// Bildirim metni: "Yarın, 14:00 – 15:00 · Amfi 3". Gün,
  /// bildirimin gösterileceği güne göre yazılır.
  static String describe(CalendarEvent event, DateTime remindAt) {
    final day = switch (Dates.daysBetween(remindAt, event.start)) {
      0 => 'Bugün',
      1 => 'Yarın',
      _ => Dates.dayMonthWeekday(event.start),
    };

    final time = event.isAllDay
        ? 'Tüm gün'
        : event.isMultiDay || !event.end.isAfter(event.start)
        ? Dates.time(event.start)
        : '${Dates.time(event.start)} – ${Dates.time(event.end)}';

    return ['$day, $time', ?event.location].join(' · ');
  }

  /// Aynı hatırlatma her eşitlemede aynı numarayı alır; böylece
  /// değişmeyen bildirimler yeniden kurulmaz.
  static int _idOf(ReminderOccurrence occurrence) {
    final key =
        '${occurrence.reminder.id}@'
        '${occurrence.remindAt.millisecondsSinceEpoch}';

    // FNV-1a; String.hashCode Dart sürümleri arasında değişebilir.
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  ReminderNotification snoozeUntil(DateTime time) => ReminderNotification(
    id: id,
    at: time,
    title: title,
    body: body,
    target: target,
    userId: userId,
    isSnoozed: true,
  );

  // ---------------------------------------------------------------
  // Bildirimle birlikte saklanan veri

  String encode() => jsonEncode({
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'body': body,
    'eventId': target.eventId,
    'date': target.occurrenceDate,
    'userId': userId,
    'snoozed': isSnoozed,
  });

  /// Deneme bildirimi gibi başka kaynaklı verilerde null döner.
  static ReminderNotification? decode(int? id, String? payload) {
    if (id == null || payload == null) return null;

    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;

      return ReminderNotification(
        id: id,
        at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
        title: json['title'] as String,
        body: json['body'] as String,
        target: (
          eventId: json['eventId'] as int,
          occurrenceDate: json['date'] as String?,
        ),
        userId: json['userId'] as int,
        isSnoozed: json['snoozed'] as bool,
      );
    } on Object {
      return null;
    }
  }
}

/// Telefonun bildirim sistemiyle bağlantı. Testlerde sahtesi kullanılır.
abstract interface class NotificationGateway {
  /// Kullanıcının dokunduğu bildirimin etkinliği; açılınca null yapılır.
  ValueNotifier<NotificationTarget?> get opened;

  Future<void> initialize();

  /// Android bu uygulamanın bildirim göstermesine izin veriyor mu?
  Future<bool> isAllowed();

  /// İzin penceresini açar; izin verildiyse true döner.
  Future<bool> requestPermission();

  Future<void> openSystemSettings();

  /// Kurulu bildirimleri [notifications] ile aynı hâle getirir.
  Future<void> replaceScheduled(
    List<ReminderNotification> notifications, {
    required int userId,
  });

  /// Kurulu ve ekrandaki tüm bildirimleri kaldırır.
  Future<void> clear();

  Future<void> showSample();
}
