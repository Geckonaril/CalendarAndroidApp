import 'package:flutter/foundation.dart';

import '../utils/dates.dart';

enum RecurrenceFrequency {
  daily('Daily', 'gün', 'günde'),
  weekly('Weekly', 'hafta', 'haftada'),
  monthly('Monthly', 'ay', 'ayda'),
  yearly('Yearly', 'yıl', 'yılda');

  const RecurrenceFrequency(this.apiName, this.unit, this.unitLocative);

  final String apiName;

  /// "gün", "hafta"…
  final String unit;

  /// "2 günde bir" ifadesindeki hâli.
  final String unitLocative;

  static RecurrenceFrequency parse(String value) =>
      values.firstWhere((f) => f.apiName == value);
}

/// Etkinliğin tekrar kuralı. Tekrarların hangi günlere düştüğünü
/// API hesaplar; burada yalnızca kural düzenlenir ve metne çevrilir.
@immutable
class RecurrenceRule {
  final RecurrenceFrequency frequency;

  /// Kaç günde / haftada / ayda / yılda bir.
  final int interval;

  /// Haftalık tekrarda günler: 1 = Pazartesi … 7 = Pazar.
  final Set<int> weekdays;

  /// Son tekrar günü (dahil). Boşsa süresiz tekrarlar.
  final DateTime? until;

  const RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.weekdays = const {},
    this.until,
  });

  static const _workdays = {1, 2, 3, 4, 5};

  /// İki tekrar arasındaki en kısa süre; etkinlik bundan uzun olamaz.
  Duration get shortestPeriod => Duration(
    days:
        interval *
        switch (frequency) {
          RecurrenceFrequency.daily => 1,
          RecurrenceFrequency.weekly => 7,
          RecurrenceFrequency.monthly => 28,
          RecurrenceFrequency.yearly => 365,
        },
  );

  factory RecurrenceRule.fromJson(Map<String, dynamic> json) {
    final until = json['until'] as String?;

    return RecurrenceRule(
      frequency: RecurrenceFrequency.parse(json['frequency'] as String),
      interval: json['interval'] as int? ?? 1,
      weekdays: {...(json['weekdays'] as List<dynamic>? ?? const []).cast()},
      until: until == null ? null : DateTime.parse(until),
    );
  }

  Map<String, dynamic> toJson() => {
    'frequency': frequency.apiName,
    'interval': interval,
    'weekdays': frequency == RecurrenceFrequency.weekly
        ? (weekdays.toList()..sort())
        : const <int>[],
    'until': until == null ? null : dateKey(until!),
  };

  /// API'nin beklediği gün biçimi: 2026-12-25
  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    Set<int>? weekdays,
    DateTime? Function()? until,
  }) => RecurrenceRule(
    frequency: frequency ?? this.frequency,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    until: until == null ? this.until : until(),
  );

  /// Etkinliğin başlangıç günü değiştiğinde haftalık kuraldaki
  /// eski günün yerine yenisini koyar.
  RecurrenceRule moveStart(DateTime from, DateTime to) {
    if (frequency != RecurrenceFrequency.weekly || from.weekday == to.weekday) {
      return this;
    }

    return copyWith(
      weekdays: {...weekdays.where((day) => day != from.weekday), to.weekday},
    );
  }

  /// Kuralı okunur metne çevirir: "2 haftada bir Pzt, Çar".
  String describe(DateTime start) {
    final text = switch (frequency) {
      RecurrenceFrequency.daily => _every(),
      RecurrenceFrequency.weekly => _describeWeekly(start),
      RecurrenceFrequency.monthly =>
        interval == 1
            ? 'Her ayın ${_dayLocative(start.day)}'
            : '${_every()}, ayın ${_dayLocative(start.day)}',
      RecurrenceFrequency.yearly => '${_every()} ${Dates.dayMonth(start)}',
    };

    return until == null ? text : '$text · Bitiş: ${Dates.medium(until!)}';
  }

  String _every() => interval == 1
      ? 'Her ${frequency.unit}'
      : '$interval ${frequency.unitLocative} bir';

  String _describeWeekly(DateTime start) {
    final days = {...weekdays, start.weekday};

    if (interval == 1 && days.length == 7) return 'Her gün';
    if (interval == 1 && setEquals(days, _workdays)) {
      return 'Hafta içi her gün';
    }

    if (days.length == 1) {
      return '${_every()} ${Dates.weekdayNames[days.first - 1]}';
    }

    final names = (days.toList()..sort()).map(Dates.weekdayShort).join(', ');
    return '${_every()} $names';
  }

  /// Gün sayısına Türkçe bulunma ekini getirir: 3'ünde, 6'sında, 20'sinde.
  static String _dayLocative(int day) {
    const byUnit = {
      1: 'inde',
      2: 'sinde',
      3: 'ünde',
      4: 'ünde',
      5: 'inde',
      6: 'sında',
      7: 'sinde',
      8: 'inde',
      9: 'unda',
    };
    const byTen = {10: 'unda', 20: 'sinde', 30: 'unda'};

    return "$day'${byUnit[day % 10] ?? byTen[day]}";
  }

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule &&
      other.frequency == frequency &&
      other.interval == interval &&
      setEquals(other.weekdays, weekdays) &&
      other.until == until;

  @override
  int get hashCode => Object.hash(
    frequency,
    interval,
    Object.hashAllUnordered(weekdays),
    until,
  );
}
