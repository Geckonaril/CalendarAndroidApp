import '../models/calendar_event.dart';
import '../models/event_query.dart';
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

    return _parseList(data);
  }

  /// Etkinliklerde arar ve filtreler. Seriler tek kayıt olarak,
  /// dönemdeki en yakın tekrarıyla gelir.
  Future<EventPage> search(
    EventQuery query, {
    required int page,
    required int pageSize,
  }) async {
    final data = await _api.get(
      '$_path/search',
      query: {
        ...query.toParameters(),
        'page': '$page',
        'pageSize': '$pageSize',
      },
    );
    final json = Map<String, dynamic>.from(data);

    return EventPage(
      items: _parseList(json['items']),
      upcomingCount: json['upcomingCount'] as int,
      pastCount: json['pastCount'] as int,
    );
  }

  /// Tek bir etkinlik; seride [occurrenceDate] günündeki tekrar.
  Future<CalendarEvent> get(int id, {String? occurrenceDate}) async {
    final data = await _api.get(
      '$_path/$id',
      query: {'occurrenceDate': ?occurrenceDate},
    );
    return CalendarEvent.fromJson(Map<String, dynamic>.from(data));
  }

  /// [reminders]: başlangıçtan kaç dakika önce hatırlatılacağı.
  Future<CalendarEvent> create(
    CalendarEvent event, {
    List<int>? reminders,
  }) async {
    final data = await _api.post(
      _path,
      event.toRequestJson(reminders: reminders),
    );
    return CalendarEvent.fromJson(Map<String, dynamic>.from(data));
  }

  /// Tekrarlayan etkinlikte [event], düzenlenen tekrarın yeni hâlidir;
  /// [scope] değişikliğin serinin hangi bölümüne uygulanacağını belirler.
  /// [reminders] verilmezse hatırlatıcılar değişmez.
  Future<CalendarEvent> update(
    CalendarEvent event,
    EventScope scope, {
    List<int>? reminders,
  }) async {
    final data = await _api.put(
      '$_path/${event.id}',
      event.toRequestJson(reminders: reminders),
      query: _scopeQuery(event, scope),
    );
    return CalendarEvent.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> delete(CalendarEvent event, EventScope scope) =>
      _api.delete('$_path/${event.id}', query: _scopeQuery(event, scope));

  static List<CalendarEvent> _parseList(dynamic data) => [
    for (final item in data as List<dynamic>)
      CalendarEvent.fromJson(Map<String, dynamic>.from(item)),
  ];

  static Map<String, String> _scopeQuery(
    CalendarEvent event,
    EventScope scope,
  ) => {'scope': scope.apiName, 'occurrenceDate': ?event.occurrenceDate};
}
