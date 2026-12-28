import '../models/event_reminder.dart';
import 'api_client.dart';

/// /api/reminders uç noktaları.
class ReminderService {
  static const _path = '/reminders';

  final ApiClient _api;

  const ReminderService(this._api);

  /// [from] (dahil) ile [to] (hariç) arasında gerçekleşecek
  /// hatırlatmalar, zaman sırasıyla. Seriler tekrarlarına ayrılmıştır.
  Future<List<ReminderOccurrence>> upcoming(DateTime from, DateTime to) async {
    final data = await _api.get(
      _path,
      query: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );

    return [
      for (final item in data as List<dynamic>)
        ReminderOccurrence.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<void> setEnabled(EventReminder reminder, bool isEnabled) => _api.put(
    '$_path/${reminder.id}',
    {'minutesBefore': reminder.minutesBefore, 'isEnabled': isEnabled},
  );
}
