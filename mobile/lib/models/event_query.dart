import 'package:flutter/foundation.dart';

import 'calendar_event.dart';

enum EventPeriod {
  upcoming('Upcoming', 'Yaklaşan'),
  past('Past', 'Geçmiş');

  const EventPeriod(this.apiName, this.label);

  final String apiName;
  final String label;
}

/// Etkinlik arama ve filtreleme ölçütleri.
@immutable
class EventQuery {
  final String text;
  final EventPeriod period;
  final Set<int> calendarIds;
  final Set<int> categoryIds;

  /// Tarih aralığının ilk ve son günü (ikisi de dahil).
  final DateTime? firstDay;
  final DateTime? lastDay;

  final bool hasReminder;
  final bool isRecurring;

  const EventQuery({
    this.text = '',
    this.period = EventPeriod.upcoming,
    this.calendarIds = const {},
    this.categoryIds = const {},
    this.firstDay,
    this.lastDay,
    this.hasReminder = false,
    this.isRecurring = false,
  });

  EventQuery copyWith({
    String? text,
    EventPeriod? period,
    Set<int>? calendarIds,
    Set<int>? categoryIds,
    (DateTime, DateTime)? Function()? days,
    bool? hasReminder,
    bool? isRecurring,
  }) {
    final range = days == null ? (firstDay, lastDay) : days();

    return EventQuery(
      text: text ?? this.text,
      period: period ?? this.period,
      calendarIds: calendarIds ?? this.calendarIds,
      categoryIds: categoryIds ?? this.categoryIds,
      firstDay: range?.$1,
      lastDay: range?.$2,
      hasReminder: hasReminder ?? this.hasReminder,
      isRecurring: isRecurring ?? this.isRecurring,
    );
  }

  /// Metin ve dönem korunur, filtreler kalkar.
  EventQuery withoutFilters() => EventQuery(text: text, period: period);

  bool get hasFilters =>
      calendarIds.isNotEmpty ||
      categoryIds.isNotEmpty ||
      firstDay != null ||
      hasReminder ||
      isRecurring;

  bool get isEmpty => text.trim().isEmpty && !hasFilters;

  Map<String, Object> toParameters() {
    final last = lastDay;

    return {
      if (text.trim().isNotEmpty) 'q': text.trim(),
      'period': period.apiName,
      if (calendarIds.isNotEmpty)
        'calendarId': [for (final id in calendarIds) '$id'],
      if (categoryIds.isNotEmpty)
        'categoryId': [for (final id in categoryIds) '$id'],
      'from': ?firstDay?.toUtc().toIso8601String(),
      if (last != null)
        'to': DateTime(
          last.year,
          last.month,
          last.day + 1,
        ).toUtc().toIso8601String(),
      if (hasReminder) 'hasReminder': 'true',
      if (isRecurring) 'isRecurring': 'true',
    };
  }
}

/// Arama sonucunun bir sayfası ve iki dönemin toplam kayıt sayısı.
class EventPage {
  final List<CalendarEvent> items;
  final int upcomingCount;
  final int pastCount;

  const EventPage({
    required this.items,
    required this.upcomingCount,
    required this.pastCount,
  });

  int countOf(EventPeriod period) => switch (period) {
    EventPeriod.upcoming => upcomingCount,
    EventPeriod.past => pastCount,
  };
}
