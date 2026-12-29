import '../models/app_user.dart';
import 'api_client.dart';
import 'session_store.dart';
import 'token_info.dart';

/// Kayıt, giriş ve oturumun geri yüklenmesi.
class AuthService {
  /// Süresinin bitmesine bundan az kalan oturum yenilenir; uygulama
  /// ayda bir bile açılsa kullanıcıdan yeniden giriş istenmez.
  static const _renewBefore = Duration(days: 20);

  final ApiClient _api;
  final SessionStore _session;

  AuthService({required this._api, required this._session});

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) => _authenticate('/auth/register', {
    'name': name,
    'email': email,
    'password': password,
  });

  Future<AppUser> login({required String email, required String password}) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<AppUser> _authenticate(String path, Map<String, dynamic> body) async {
    return _saveSession(await _api.post(path, body, authorized: false));
  }

  Future<AppUser> _saveSession(dynamic data) async {
    await _session.save(data['token'] as String);
    return AppUser.fromJson(Map<String, dynamic>.from(data));
  }

  /// Saklanan token hâlâ geçerliyse kullanıcıyı döndürür.
  /// Bağlantı hatasında token silinmez; hata çağırana iletilir.
  Future<AppUser?> restoreSession() async {
    if (await _session.readToken() == null) return null;

    try {
      final data = await _api.get('/auth/me');
      await _renewIfNeeded();
      return AppUser.fromJson(Map<String, dynamic>.from(data));
    } on SessionExpiredException {
      await _session.clear();
      return null;
    }
  }

  /// Yenilenemezse eldeki token süresi dolana kadar kullanılır.
  Future<void> _renewIfNeeded() async {
    final expiry = tokenExpiry(await _session.readToken() ?? '');
    if (expiry == null || expiry.difference(DateTime.now()) > _renewBefore) {
      return;
    }

    try {
      await _saveSession(await _api.post('/auth/refresh', const {}));
    } on SessionExpiredException {
      rethrow;
    } on ApiException {
      return;
    }
  }

  // ---------------------------------------------------------------
  // Hesap

  Future<AppUser> rename(String name) async {
    final data = await _api.put('/account', {'name': name});
    return AppUser.fromJson(Map<String, dynamic>.from(data));
  }

  /// Diğer cihazlardaki oturumlar kapanır, bu cihaz yeni token alır.
  Future<void> changePassword({
    required String current,
    required String next,
  }) async => _saveSession(
    await _api.put('/account/password', {
      'currentPassword': current,
      'newPassword': next,
    }),
  );

  Future<void> deleteAccount(String password) =>
      _api.post('/account/delete', {'password': password});

  Future<void> logout() => _session.clear();
}
