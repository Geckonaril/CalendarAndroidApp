import '../models/event_category.dart';
import 'api_client.dart';

/// /api/categories uç noktaları.
class CategoryService {
  static const _path = '/categories';

  final ApiClient _api;

  const CategoryService(this._api);

  Future<List<EventCategory>> list() async {
    final data = await _api.get(_path);

    return [
      for (final item in data as List<dynamic>)
        EventCategory.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Future<EventCategory> create({
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    final data = await _api.post(_path, {
      'name': name,
      'colorHex': colorHex,
      'iconKey': iconKey,
    });
    return EventCategory.fromJson(Map<String, dynamic>.from(data));
  }

  Future<EventCategory> update(
    int id, {
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    final data = await _api.put('$_path/$id', {
      'name': name,
      'colorHex': colorHex,
      'iconKey': iconKey,
    });
    return EventCategory.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> delete(int id) => _api.delete('$_path/$id');
}
