import '../models/admin_models.dart';
import '../models/announcement.dart';
import '../models/app_user.dart';
import '../models/event_category.dart';
import 'api_client.dart';

/// /api/admin uç noktaları. API yönetici olmayanlara 403 döner.
class AdminService {
  static const _users = '/admin/users';
  static const _categories = '/admin/categories';
  static const _announcements = '/admin/announcements';

  final ApiClient _api;

  const AdminService(this._api);

  Future<AdminStats> stats() async =>
      AdminStats.fromJson(_object(await _api.get('/admin/stats')));

  // ---------------------------------------------------------------
  // Kullanıcılar

  Future<UserPage> users({
    required String text,
    required UserFilter filter,
    required int page,
    required int pageSize,
  }) async {
    final json = _object(
      await _api.get(
        _users,
        query: {
          if (text.trim().isNotEmpty) 'q': text.trim(),
          ...filter.parameters,
          'page': '$page',
          'pageSize': '$pageSize',
        },
      ),
    );

    return UserPage(
      items: _list(json['items'], AdminUser.fromJson),
      total: json['total'] as int,
    );
  }

  Future<AdminUser> setRole(int userId, {required bool isAdmin}) async =>
      AdminUser.fromJson(
        _object(
          await _api.put('$_users/$userId/role', {
            'role': isAdmin ? AppUser.adminRole : AppUser.userRole,
          }),
        ),
      );

  Future<AdminUser> setActive(int userId, {required bool isActive}) async =>
      AdminUser.fromJson(
        _object(
          await _api.put('$_users/$userId/status', {'isActive': isActive}),
        ),
      );

  /// Kullanıcıya iletilecek geçici parolayı döndürür.
  Future<String> resetPassword(int userId) async {
    final data = await _api.post('$_users/$userId/password-reset', const {});
    return _object(data)['password'] as String;
  }

  Future<void> deleteUser(int userId) => _api.delete('$_users/$userId');

  // ---------------------------------------------------------------
  // Hazır kategoriler

  Future<List<EventCategory>> categories() async =>
      _list(await _api.get(_categories), EventCategory.fromJson);

  Future<EventCategory> saveCategory({
    int? id,
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    final body = {'name': name, 'colorHex': colorHex, 'iconKey': iconKey};

    return EventCategory.fromJson(
      _object(
        id == null
            ? await _api.post(_categories, body)
            : await _api.put('$_categories/$id', body),
      ),
    );
  }

  Future<void> deleteCategory(int id) => _api.delete('$_categories/$id');

  // ---------------------------------------------------------------
  // Duyurular

  Future<List<Announcement>> announcements() async =>
      _list(await _api.get(_announcements), Announcement.fromJson);

  Future<void> saveAnnouncement({
    int? id,
    required String title,
    required String message,
    DateTime? expiresAt,
  }) {
    final body = {
      'title': title,
      'message': message,
      'expiresAtUtc': expiresAt?.toUtc().toIso8601String(),
    };

    return id == null
        ? _api.post(_announcements, body)
        : _api.put('$_announcements/$id', body);
  }

  Future<void> deleteAnnouncement(int id) => _api.delete('$_announcements/$id');

  // ---------------------------------------------------------------

  static Map<String, dynamic> _object(dynamic data) =>
      Map<String, dynamic>.from(data as Map);

  static List<T> _list<T>(
    dynamic data,
    T Function(Map<String, dynamic>) parse,
  ) => [for (final item in data as List<dynamic>) parse(_object(item))];
}
