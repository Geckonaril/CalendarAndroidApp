import '../utils/date_utils.dart';

/// API'deki Events kaydının mobil tarafta karşılığı.
/// Tarihler uygulama içinde yerel saatle tutulur,
/// API'ye gönderilirken UTC'ye çevrilir.
class CalendarEvent {
  final int? id;
  final String title;
  final String? description;
  final String? location;
  final DateTime start;
  final DateTime end;
  final bool isAllDay;
  final int? calendarId;
  final String? calendarName;
  final String? calendarColorHex;
  final int? categoryId;
  final String? categoryName;
  final String? categoryColorHex;

  const CalendarEvent({
    this.id,
    required this.title,
    this.description,
    this.location,
    required this.start,
    required this.end,
    this.isAllDay = false,
    this.calendarId,
    this.calendarName,
    this.calendarColorHex,
    this.categoryId,
    this.categoryName,
    this.categoryColorHex,
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String?,
      location: json['location'] as String?,
      start: DateTime.parse(json['startAtUtc'] as String).toLocal(),
      end: DateTime.parse(json['endAtUtc'] as String).toLocal(),
      isAllDay: json['isAllDay'] as bool? ?? false,
      calendarId: json['calendarId'] as int?,
      calendarName: json['calendarName'] as String?,
      calendarColorHex: json['calendarColorHex'] as String?,
      categoryId: json['categoryId'] as int?,
      categoryName: json['categoryName'] as String?,
      categoryColorHex: json['categoryColorHex'] as String?,
    );
  }

  Map<String, dynamic> toRequestJson() => {
    'title': title,
    'description': description,
    'location': location,
    'startAtUtc': start.toUtc().toIso8601String(),
    'endAtUtc': end.toUtc().toIso8601String(),
    'isAllDay': isAllDay,
    'calendarId': calendarId,
    'categoryId': categoryId,
  };

  /// Etkinliğin rengi: önce kategori, yoksa takvim rengi.
  String? get colorHex => categoryColorHex ?? calendarColorHex;

  /// Etkinlik verilen günle kesişiyor mu? (çok günlü etkinlikler dahil)
  bool occursOn(DateTime day) {
    final dayStart = TarihYardimci.gunBasi(day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    return start.isBefore(dayEnd) && !end.isBefore(dayStart);
  }

  /// Liste ve kartlarda gösterilecek zaman metni.
  String timeLabel() {
    if (isAllDay) return 'Tüm gün';

    final saatAraligi =
        '${TarihYardimci.saat(start)} – ${TarihYardimci.saat(end)}';

    if (TarihYardimci.ayniGun(start, end)) return saatAraligi;

    return '${TarihYardimci.kisaTarih(start)} ${TarihYardimci.saat(start)} – '
        '${TarihYardimci.kisaTarih(end)} ${TarihYardimci.saat(end)}';
  }
}
