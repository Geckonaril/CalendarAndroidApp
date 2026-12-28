import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// JWT'yi cihazın güvenli deposunda saklar.
/// Her istekte diske gidilmemesi için bellekte de tutar.
class SessionStore {
  static const _tokenKey = 'access_token';

  final FlutterSecureStorage _storage;

  String? _token;
  bool _loaded = false;

  SessionStore([this._storage = const FlutterSecureStorage()]);

  Future<String?> readToken() async {
    if (!_loaded) {
      _token = await _readStored();
      _loaded = true;
    }
    return _token;
  }

  Future<String?> _readStored() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on PlatformException {
      // Cihazın anahtar deposu sıfırlanmışsa eski kayıt çözülemez;
      // silinir ve kullanıcı yeniden giriş yapar.
      await _storage.deleteAll();
      return null;
    }
  }

  Future<void> save(String token) async {
    _token = token;
    _loaded = true;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clear() async {
    _token = null;
    _loaded = true;
    await _storage.delete(key: _tokenKey);
  }
}
