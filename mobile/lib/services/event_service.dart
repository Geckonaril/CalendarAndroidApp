import '../models/calendar_event.dart';
import 'api_client.dart';

/// /api/events uç noktaları için CRUD istemcisi.
class EventService {
  static const _path = '/events';

  final ApiClient _api;

  const EventService(this._api);

  /// [from] (dahil) ile [to] (hariç) arasındaki etkinlikler.
  /// Seriler, aralığa düşen tekrarlarına ayrılmış olarak gelir.
  Future<List<CalendarEvent>> list(DateTime from, DateTime to) async {
    final data = await _api.get(
      _path,
      query: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );

    return [
      for (final item in data as List<dynamic>)
        CalendarEvent.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<CalendarEvent> create(CalendarEvent event) async {
    final data = await _api.post(_path, event.toRequestJson());
    return CalendarEvent.fromJson(Map<String, dynamic>.from(data));
  }

  /// Tekrarlayan etkinlikte [event], düzenlenen tekrarın yeni hâlidir;
  /// [scope] değişikliğin serinin hangi bölümüne uygulanacağını belirler.
  Future<CalendarEvent> update(CalendarEvent event, EventScope scope) async {
    final data = await _api.put(
      '$_path/${event.id}',
      event.toRequestJson(),
      query: _scopeQuery(event, scope),
    );
    return CalendarEvent.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> delete(CalendarEvent event, EventScope scope) =>
      _api.delete('$_path/${event.id}', query: _scopeQuery(event, scope));

  static Map<String, String> _scopeQuery(
    CalendarEvent event,
    EventScope scope,
  ) => {'scope': scope.apiName, 'occurrenceDate': ?event.occurrenceDate};
}
