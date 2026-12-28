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

/// Token geçersiz veya süresi dolmuş.
class SessionExpiredException extends ApiException {
  const SessionExpiredException()
    : super('Oturum süresi doldu. Lütfen yeniden giriş yap.');
}

/// Sunucuya ulaşılamıyor.
class ConnectionException extends ApiException {
  /// Bağlantı kopmadı, yanıt zamanında gelmedi.
  final bool isTimeout;

  const ConnectionException({this.isTimeout = false})
    : super('Sunucuya ulaşılamıyor. Bağlantını kontrol edip tekrar dene.');
}

/// Hata nesnesini kullanıcıya gösterilecek metne çevirir.
String errorText(Object error) =>
    error is ApiException ? error.message : 'Beklenmeyen bir hata oluştu.';

/// Tüm API istekleri bu sınıftan geçer: adres, token,
/// zaman aşımı ve hata mesajları tek yerde yönetilir.
class ApiClient {
  final SessionStore _session;
  final http.Client _client;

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

    if (authorized) {
      final token = await _session.readToken();
      if (token == null) throw const SessionExpiredException();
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
      throw const ConnectionException(isTimeout: true);
    } on http.ClientException {
      throw const ConnectionException();
    }

    if (authorized && response.statusCode == 401) {
      throw const SessionExpiredException();
    }

    final decoded = _tryDecode(response);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_errorMessage(decoded, response.statusCode));
    }

    return decoded;
  }

  static dynamic _tryDecode(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;

    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  static String _errorMessage(dynamic body, int status) {
    if (body is Map) {
      final message = body['message'];
      if (message is String && message.isNotEmpty) return message;
    }

    return switch (status) {
      403 => 'Bu işlem için yetkin yok.',
      404 => 'Kayıt bulunamadı.',
      _ => 'İşlem gerçekleştirilemedi ($status).',
    };
  }
}
