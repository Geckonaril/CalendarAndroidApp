import '../models/app_user.dart';
import 'api_client.dart';
import 'session_store.dart';

/// Kayıt, giriş ve oturumun geri yüklenmesi.
class AuthService {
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
    final data = await _api.post(path, body, authorized: false);

    await _session.save(data['token'] as String);

    return AppUser.fromJson(Map<String, dynamic>.from(data));
  }

  /// Saklanan token hâlâ geçerliyse kullanıcıyı döndürür.
  /// Bağlantı hatasında token silinmez; hata çağırana iletilir.
  Future<AppUser?> restoreSession() async {
    if (await _session.readToken() == null) return null;

    try {
      final data = await _api.get('/auth/me');
      return AppUser.fromJson(Map<String, dynamic>.from(data));
    } on SessionExpiredException {
      await _session.clear();
      return null;
    }
  }

  Future<void> logout() => _session.clear();
}
