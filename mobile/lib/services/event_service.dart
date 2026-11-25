import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/calendar_event.dart';
import 'api_config.dart';
import 'auth_service.dart';

/// API'den dönen hata mesajını taşır.
class ApiException implements Exception {
  final String message;

  const ApiException(this.message);

  @override
  String toString() => message;
}

/// Token geçersiz veya süresi dolmuş olduğunda fırlatılır.
class SessionExpiredException extends ApiException {
  const SessionExpiredException()
    : super('Oturum süresi doldu. Lütfen yeniden giriş yapın.');
}

/// /api/events uç noktaları için CRUD istemcisi.
class EventService {
  static const baseUrl = '${ApiConfig.baseUrl}/events';

  final AuthService _auth;
  final http.Client _client;

  EventService({AuthService? auth, http.Client? client})
    : _auth = auth ?? AuthService(),
      _client = client ?? http.Client();

  /// [from] ile [to] aralığıyla kesişen etkinlikleri getirir.
  Future<List<CalendarEvent>> getEvents({
    required DateTime from,
    required DateTime to,
  }) async {
    final uri = Uri.parse(baseUrl).replace(
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );

    final response = await _client
        .get(uri, headers: await _headers())
        .timeout(ApiConfig.timeout);

    final data = _handle(response, 200) as List<dynamic>;

    return data
        .map((e) => CalendarEvent.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<CalendarEvent> create(CalendarEvent event) async {
    final response = await _client
        .post(
          Uri.parse(baseUrl),
          headers: await _headers(),
          body: jsonEncode(event.toRequestJson()),
        )
        .timeout(ApiConfig.timeout);

    return CalendarEvent.fromJson(
      Map<String, dynamic>.from(_handle(response, 201)),
    );
  }

  Future<CalendarEvent> update(CalendarEvent event) async {
    if (event.id == null) {
      throw const ApiException('Güncellenecek etkinlik bulunamadı.');
    }

    final response = await _client
        .put(
          Uri.parse('$baseUrl/${event.id}'),
          headers: await _headers(),
          body: jsonEncode(event.toRequestJson()),
        )
        .timeout(ApiConfig.timeout);

    return CalendarEvent.fromJson(
      Map<String, dynamic>.from(_handle(response, 200)),
    );
  }

  Future<void> delete(int id) async {
    final response = await _client
        .delete(Uri.parse('$baseUrl/$id'), headers: await _headers())
        .timeout(ApiConfig.timeout);

    _handle(response, 204);
  }

  Future<Map<String, String>> _headers() async {
    final token = await _auth.getToken();

    if (token == null) throw const SessionExpiredException();

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  dynamic _handle(http.Response response, int expectedStatus) {
    if (response.statusCode == 401) {
      throw const SessionExpiredException();
    }

    final body = response.body.isEmpty ? null : _tryDecode(response.body);

    if (response.statusCode != expectedStatus) {
      throw ApiException(_errorMessage(body, response.statusCode));
    }

    return body;
  }

  static dynamic _tryDecode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  /// Hem {message: ...} hem de ASP.NET doğrulama hatası
  /// (ProblemDetails: {errors: {alan: [mesaj]}}) biçimlerini okur.
  static String _errorMessage(dynamic body, int status) {
    if (body is Map) {
      final message = body['message'];
      if (message is String && message.isNotEmpty) return message;

      final errors = body['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
      }

      final title = body['title'];
      if (title is String && title.isNotEmpty) return title;
    }

    if (status == 404) return 'Etkinlik bulunamadı.';
    if (status == 403) return 'Bu işlem için yetkiniz yok.';

    return 'İşlem gerçekleştirilemedi ($status).';
  }
}
