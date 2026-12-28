import '../models/user_calendar.dart';
import 'api_client.dart';

/// /api/calendars uç noktaları: takvim yönetimi ve görünürlük.
class CalendarService {
  static const _path = '/calendars';

  final ApiClient _api;

  const CalendarService(this._api);

  Future<List<UserCalendar>> list() async => _parseList(await _api.get(_path));

  Future<UserCalendar> create({
    required String name,
    String? description,
    required String colorHex,
    bool isDefault = false,
  }) async {
    final data = await _api.post(
      _path,
      _body(name, description, colorHex, isDefault),
    );
    return UserCalendar.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UserCalendar> update(
    int id, {
    required String name,
    String? description,
    required String colorHex,
    bool isDefault = false,
  }) async {
    final data = await _api.put(
      '$_path/$id',
      _body(name, description, colorHex, isDefault),
    );
    return UserCalendar.fromJson(Map<String, dynamic>.from(data));
  }

  /// Yalnızca verilen takvimler gösterilir, diğerleri gizlenir.
  Future<List<UserCalendar>> setVisible(Iterable<int> ids) async => _parseList(
    await _api.put('$_path/visibility', {'visibleCalendarIds': ids.toList()}),
  );

  Future<void> delete(int id) => _api.delete('$_path/$id');

  static Map<String, dynamic> _body(
    String name,
    String? description,
    String colorHex,
    bool isDefault,
  ) => {
    'name': name,
    'description': description,
    'colorHex': colorHex,
    'isDefault': isDefault,
  };

  static List<UserCalendar> _parseList(dynamic data) => [
    for (final item in data as List<dynamic>)
      UserCalendar.fromJson(Map<String, dynamic>.from(item)),
  ];
}
