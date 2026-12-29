import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'session_store.dart';

/// API'den dönen veya bağlantı sırasında oluşan hata.
/// Mesaj doğrudan kullanıcıya gösterilebilir.
class ApiException implements Exception {
  final String message;

  const ApiException(this.message);

  @override
  String toString() => message;
}

/// Oturum artık geçerli değil: süresi dolmuş, hesap silinmiş
/// veya askıya alınmış.
class SessionExpiredException extends ApiException {
  const SessionExpiredException([
    super.message = 'Oturum süresi doldu. Lütfen yeniden giriş yap.',
  ]);
}

/// Sunucuya ulaşılamıyor.
class ConnectionException extends ApiException {
  /// Bağlantı kopmadı, yanıt zamanında gelmedi.
  final bool isTimeout;

  const ConnectionException()
    : isTimeout = false,
      super('Sunucuya ulaşılamıyor. Bağlantını kontrol edip tekrar dene.');

  const ConnectionException.timeout()
    : isTimeout = true,
      super('Sunucu zamanında yanıt vermedi. Biraz sonra tekrar dene.');

  /// Yanıtı gelmeyen kaydetme veya silme sunucuda tamamlanmış olabilir;
  /// kullanıcı aynı işlemi iki kez yapmasın diye uyarılır.
  const ConnectionException.unconfirmed()
    : isTimeout = true,
      super(
        'Sunucu zamanında yanıt vermedi. Tekrar denemeden önce '
        'değişikliğin kaydedilip kaydedilmediğine bak.',
      );
}

/// Hata nesnesini kullanıcıya gösterilecek metne çevirir.
String errorText(Object error) =>
    error is ApiException ? error.message : 'Beklenmeyen bir hata oluştu.';

/// Tüm API istekleri bu sınıftan geçer: adres, token,
/// zaman aşımı ve hata mesajları tek yerde yönetilir.
class ApiClient {
  final SessionStore _session;
  final http.Client _client;

  /// Oturum geçersiz olduğunda, hata fırlatılmadan önce sunucunun
  /// açıklamasıyla çağrılır.
  void Function(String message)? onSessionExpired;

  /// İstek yetki yetersizliğinden reddedildi; kullanıcının rolü
  /// değişmiş olabilir.
  void Function()? onForbidden;

  ApiClient({required this._session, http.Client? client})
    : _client = client ?? http.Client();

  /// [query] değerleri metin ya da (yinelenen parametreler için) metin
  /// listesi olabilir.
  Future<dynamic> get(String path, {Map<String, Object>? query}) async {
    try {
      return await _send('GET', path, query: query);
    } on ConnectionException catch (error) {
      if (error.isTimeout) rethrow;

      // API yeniden başlatıldığında eski bağlantı kopmuş olabilir;
      // okuma isteği yan etkisiz olduğu için bir kez daha denenir.
      return _send('GET', path, query: query);
    }
  }

  Future<dynamic> post(String path, Object body, {bool authorized = true}) =>
      _send('POST', path, body: body, authorized: authorized);

  Future<dynamic> put(String path, Object body, {Map<String, String>? query}) =>
      _send('PUT', path, body: body, query: query);

  Future<void> delete(String path, {Map<String, String>? query}) =>
      _send('DELETE', path, query: query);

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, Object>? query,
    bool authorized = true,
  }) async {
    final request = http.Request(
      method,
      Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query),
    );

    request.headers['Accept'] = 'application/json';

    final token = authorized ? await _session.readToken() : null;

    if (authorized) {
      if (token == null) _expireSession(null);
      request.headers['Authorization'] = 'Bearer $token';
    }

    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }

    final http.Response response;

    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw method == 'GET'
          ? const ConnectionException.timeout()
          : const ConnectionException.unconfirmed();
    } on http.ClientException {
      throw const ConnectionException();
    }

    final decoded = _tryDecode(response);

    if (authorized && response.statusCode == 401) {
      // İstek yoldayken token yenilendiyse (parola değişimi gibi)
      // oturum geçerlidir; istek yeni tokenla bir kez daha gönderilir.
      if (await _session.readToken() case final current?
          when current != token) {
        return _send(method, path, body: body, query: query);
      }
      _expireSession(_messageOf(decoded));
    }
    if (authorized && response.statusCode == 403) onForbidden?.call();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_errorMessage(decoded, response.statusCode));
    }

    // Başarılı görünen ama okunamayan yanıt: adreste başka bir sunucu
    // olabilir veya yanıt yarıda kesilmiştir.
    if (decoded == null && response.bodyBytes.isNotEmpty) {
      throw const ApiException(
        'Sunucudan beklenmeyen bir yanıt geldi. Biraz sonra tekrar dene.',
      );
    }

    return decoded;
  }

  Never _expireSession(String? message) {
    final error = message == null
        ? const SessionExpiredException()
        : SessionExpiredException(message);

    onSessionExpired?.call(error.message);
    throw error;
  }

  static dynamic _tryDecode(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;

    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  static String? _messageOf(dynamic body) => switch (body) {
    {'message': final String message} when message.isNotEmpty => message,
    _ => null,
  };

  static String _errorMessage(dynamic body, int status) =>
      _messageOf(body) ??
      switch (status) {
        403 => 'Bu işlem için yetkin yok.',
        404 => 'Kayıt bulunamadı.',
        >= 500 => 'Sunucuda bir sorun oluştu. Biraz sonra tekrar dene.',
        _ => 'İşlem gerçekleştirilemedi ($status).',
      };
}
