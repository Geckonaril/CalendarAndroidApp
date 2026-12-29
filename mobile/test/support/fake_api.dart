import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:takvim_mobile/app.dart';
import 'package:takvim_mobile/state/settings_controller.dart';
import 'package:takvim_mobile/utils/dates.dart';

import 'fake_notifications.dart';

/// Testlerde gerçek API'nin yerine geçen, bellekte çalışan sunucu.
/// Tekrarlayan serileri açmaz; testler gerekli tekrarları kendisi ekler.
class FakeApi {
  final List<Map<String, dynamic>> calendars = [
    _calendar(1, 'Kişisel', '#6655D9', isDefault: true),
    _calendar(2, 'Okul', '#2A8FA8'),
  ];

  final List<Map<String, dynamic>> categories = [
    {
      'id': 1,
      'name': 'İş',
      'colorHex': '#3B6FD4',
      'iconKey': 'work',
      'isSystem': true,
      'eventCount': 0,
    },
    {
      'id': 2,
      'name': 'Spor',
      'colorHex': '#3E9A54',
      'iconKey': 'fitness',
      'isSystem': true,
      'eventCount': 0,
    },
  ];

  final List<Map<String, dynamic>> events = [];

  /// Yönetim ekranındaki kullanıcılar; ilki oturumdaki kullanıcıdır.
  late final List<Map<String, dynamic>> users = [
    _adminUser(1, 'Deniz Yılmaz', 'deniz@example.test'),
    _adminUser(2, 'Şule Çelik', 'sule@example.test', eventCount: 7),
    _adminUser(3, 'Can Demir', 'can@example.test'),
  ];

  final List<Map<String, dynamic>> announcements = [];

  /// Oturumdaki kullanıcının rolü, adı ve parolası.
  String role = 'User';
  String userName = 'Deniz Yılmaz';
  String password = 'dogru-parola';

  /// API'nin kabul ettiği token; parola değişince yenilenir.
  String token = 'test-token';

  /// 401 yanıtındaki açıklama.
  String sessionMessage = 'Oturum süresi doldu. Lütfen yeniden giriş yapın.';

  /// Gelen istekler, sırayla: "PUT /events/3?scope=This".
  final List<http.Request> requests = [];

  bool isOffline = false;

  /// Doluysa oturum dışındaki her isteğe bu yanıt verilir.
  http.Response? brokenResponse;

  /// Kaydetme istekleri işlenir ama yanıtları hiç gelmez.
  bool losesWriteResponses = false;
  bool isSessionExpired = false;
  int _nextId = 100;

  late final http.Client client = MockClient(_handle);

  static Map<String, dynamic> _calendar(
    int id,
    String name,
    String colorHex, {
    bool isDefault = false,
  }) => {
    'id': id,
    'name': name,
    'description': null,
    'colorHex': colorHex,
    'isVisible': true,
    'isDefault': isDefault,
    'eventCount': 0,
  };

  static Map<String, dynamic> _adminUser(
    int id,
    String name,
    String email, {
    int eventCount = 0,
  }) => {
    'id': id,
    'name': name,
    'email': email,
    'role': 'User',
    'isActive': true,
    'createdAtUtc': '2026-12-01T09:00:00Z',
    'lastLoginAtUtc': null,
    'calendarCount': 1,
    'eventCount': eventCount,
  };

  void addAnnouncement(String title, {String message = 'Ayrıntılar'}) =>
      announcements.insert(0, {
        'id': _nextId++,
        'title': title,
        'message': message,
        'createdAtUtc': '2026-12-28T09:00:00Z',
        'expiresAtUtc': null,
        'isActive': true,
      });

  /// Bugünden [day] gün sonrası için etkinlik ekler.
  int addEvent(
    String title, {
    int day = 0,
    int hour = 10,
    int minute = 0,
    int durationMinutes = 60,
    bool isAllDay = false,
    int spanDays = 1,
    int calendarId = 1,
    String? location,
    int? categoryId,
    List<int> reminders = const [],
    Map<String, dynamic>? recurrence,
  }) {
    final id = _nextId++;
    final date = Dates.addDays(Dates.today(), day);
    final start = isAllDay
        ? date
        : DateTime(date.year, date.month, date.day, hour, minute);
    final end = isAllDay
        ? DateTime(date.year, date.month, date.day + spanDays - 1, 23, 59)
        : start.add(Duration(minutes: durationMinutes));

    events.add(
      _complete({
        'id': id,
        'title': title,
        'description': null,
        'location': location,
        'startAtUtc': start.toUtc().toIso8601String(),
        'endAtUtc': end.toUtc().toIso8601String(),
        'isAllDay': isAllDay,
        'colorHex': null,
        'calendarId': calendarId,
        'categoryId': categoryId,
        'recurrence': recurrence,
        'reminders': [for (final minutes in reminders) _reminder(id, minutes)],
        'occurrenceDate': recurrence == null
            ? null
            : date.toIso8601String().substring(0, 10),
      }),
    );
    return id;
  }

  Map<String, dynamic> _reminder(int eventId, int minutes) => {
    'id': _nextId++,
    'eventId': eventId,
    'minutesBefore': minutes,
    'isEnabled': true,
  };

  /// Takvim ve kategori bilgilerini API gibi etkinliğe ekler.
  Map<String, dynamic> _complete(Map<String, dynamic> event) {
    final calendar = calendars.firstWhere(
      (c) => c['id'] == (event['calendarId'] ?? 1),
    );
    final category = categories
        .where((c) => c['id'] == event['categoryId'])
        .firstOrNull;

    return {
      ...event,
      'calendarId': calendar['id'],
      'calendarName': calendar['name'],
      'calendarColorHex': calendar['colorHex'],
      'categoryName': category?['name'],
      'categoryColorHex': category?['colorHex'],
      'categoryIconKey': category?['iconKey'],
    };
  }

  Iterable<http.Request> sent(String method, String path) => requests.where(
    (r) => r.method == method && r.url.path.startsWith('/api$path'),
  );

  Map<String, dynamic> bodyOf(http.Request request) =>
      jsonDecode(request.body) as Map<String, dynamic>;

  Future<http.Response> _handle(http.Request request) async {
    if (isOffline) throw http.ClientException('Bağlantı yok');

    requests.add(request);

    final path = request.url.path.replaceFirst('/api', '');
    final isAuthRequest = path == '/auth/login' || path == '/auth/register';

    if (!isAuthRequest &&
        (isSessionExpired ||
            request.headers['Authorization'] != 'Bearer $token')) {
      return _json({'message': sessionMessage}, 401);
    }

    if (brokenResponse case final response? when path != '/auth/me') {
      return response;
    }

    if (losesWriteResponses && request.method == 'POST') {
      _createEvent(request);
      return Completer<http.Response>().future;
    }

    if (path.startsWith('/admin/')) return _handleAdmin(request, path);

    final id = int.tryParse(path.split('/').last);

    return switch ((request.method, path)) {
      (_, '/auth/login') || (_, '/auth/register') => _login(request),
      ('GET', '/auth/me') => _json(_user),
      ('POST', '/auth/refresh') => _newToken(),
      ('PUT', '/account') => _rename(request),
      ('PUT', '/account/password') => _changePassword(request),
      ('POST', '/account/delete') =>
        bodyOf(request)['password'] == password
            ? http.Response('', 204)
            : _json({'message': 'Parolanız hatalı.'}, 400),
      ('GET', '/calendars') => _json(calendars),
      ('POST', '/calendars') => _createCalendar(request),
      ('PUT', '/calendars/visibility') => _setVisibility(request),
      ('GET', '/categories') => _json(categories),
      ('GET', '/announcements') => _json(announcements),
      ('GET', '/events') => _listEvents(request.url.queryParameters),
      ('GET', '/events/search') => _search(request.url),
      ('GET', '/reminders') => _listReminders(request.url.queryParameters),
      ('PUT', _) when path.startsWith('/reminders/') => _updateReminder(
        id!,
        request,
      ),
      ('GET', _) when path.startsWith('/events/') => _getEvent(id!),
      ('POST', '/events') => _createEvent(request),
      ('PUT', _) when path.startsWith('/events/') => _updateEvent(id!, request),
      ('DELETE', _) when path.startsWith('/events/') => _deleteEvent(id!),
      ('DELETE', _) when path.startsWith('/calendars/') => _deleteCalendar(id!),
      _ => _json({'message': 'Bulunamadı: $path'}, 404),
    };
  }

  Map<String, dynamic> get _user => {
    'userId': 1,
    'name': userName,
    'email': 'deniz@example.test',
    'role': role,
  };

  http.Response _login(http.Request request) =>
      bodyOf(request)['password'] == 'yanlis-parola'
      ? _json({'message': 'E-posta veya parola hatalı.'}, 401)
      : _json({..._user, 'token': token});

  http.Response _newToken() {
    token = 'yeni-token-${_nextId++}';
    return _json({..._user, 'token': token});
  }

  http.Response _rename(http.Request request) {
    userName = bodyOf(request)['name'] as String;
    return _json(_user);
  }

  http.Response _changePassword(http.Request request) {
    final body = bodyOf(request);
    if (body['currentPassword'] != password) {
      return _json({'message': 'Parolanız hatalı.'}, 400);
    }
    password = body['newPassword'] as String;
    return _newToken();
  }

  http.Response _handleAdmin(http.Request request, String path) {
    if (role != 'Admin') {
      return _json({
        'message': 'Bu işlem için yönetici yetkisi gerekiyor.',
      }, 403);
    }

    final parts = path.split('/').skip(2).toList();
    final id = parts.length > 1 ? int.parse(parts[1]) : null;

    return switch ((request.method, parts)) {
      ('GET', ['stats']) => _json({
        'userCount': users.length,
        'adminCount': users.where((u) => u['role'] == 'Admin').length,
        'suspendedCount': users.where((u) => !(u['isActive'] as bool)).length,
        'newUserCount': 0,
        'calendarCount': calendars.length,
        'eventCount': events.length,
        'systemCategoryCount': categories.length,
        'activeAnnouncementCount': announcements.length,
      }),
      ('GET', ['users']) => _listUsers(request.url.queryParameters),
      ('PUT', ['users', _, _]) => _json(
        users.firstWhere((u) => u['id'] == id)..addAll(bodyOf(request)),
      ),
      ('DELETE', ['users', _]) => _remove(users, id!),
      ('POST', ['users', _, 'password-reset']) => _json({
        'password': 'Gecici234567',
      }),
      ('GET', ['categories']) => _json(categories),
      ('POST', ['categories']) => _add(categories, {
        ...bodyOf(request),
        'isSystem': true,
        'eventCount': 0,
      }),
      ('DELETE', ['categories', _]) => _remove(categories, id!),
      ('GET', ['announcements']) => _json(announcements),
      ('POST', ['announcements']) => _add(announcements, {
        ...bodyOf(request),
        'createdAtUtc': '2026-12-29T09:00:00Z',
        'isActive': true,
      }),
      ('DELETE', ['announcements', _]) => _remove(announcements, id!),
      _ => _json({'message': 'Bulunamadı: $path'}, 404),
    };
  }

  http.Response _listUsers(Map<String, String> query) {
    final text = (query['q'] ?? '').toLowerCase();

    final matches = users
        .where(
          (u) =>
              '${u['name']} ${u['email']}'.toLowerCase().contains(text) &&
              (query['role'] == null || u['role'] == query['role']) &&
              (query['isActive'] == null ||
                  '${u['isActive']}' == query['isActive']),
        )
        .toList();

    return _json({'items': matches, 'total': matches.length});
  }

  http.Response _add(
    List<Map<String, dynamic>> list,
    Map<String, dynamic> item,
  ) {
    list.add({...item, 'id': _nextId++});
    return _json(list.last, 201);
  }

  static http.Response _remove(List<Map<String, dynamic>> list, int id) {
    list.removeWhere((item) => item['id'] == id);
    return http.Response('', 204);
  }

  http.Response _createCalendar(http.Request request) {
    final body = bodyOf(request);

    if (calendars.any((c) => c['name'] == body['name'])) {
      return _json({'message': 'Bu adda bir takviminiz zaten var.'}, 409);
    }

    final calendar = _calendar(
      _nextId++,
      body['name'] as String,
      body['colorHex'] as String,
    );
    calendars.add(calendar);
    return _json(calendar, 201);
  }

  http.Response _setVisibility(http.Request request) {
    final ids = bodyOf(request)['visibleCalendarIds'] as List<dynamic>;
    for (final calendar in calendars) {
      calendar['isVisible'] = ids.contains(calendar['id']);
    }
    return _json(calendars);
  }

  http.Response _deleteCalendar(int id) {
    calendars.removeWhere((c) => c['id'] == id);
    events.removeWhere((e) => e['calendarId'] == id);
    return http.Response('', 204);
  }

  http.Response _listEvents(Map<String, String> query) {
    final from = DateTime.parse(query['from']!);
    final to = DateTime.parse(query['to']!);

    return _json([
      for (final event in events)
        if (DateTime.parse(event['startAtUtc'] as String).isBefore(to) &&
            DateTime.parse(event['endAtUtc'] as String).isAfter(from))
          event,
    ]);
  }

  http.Response _createEvent(http.Request request) {
    final id = _nextId++;
    final body = bodyOf(request);

    final event = _complete({
      ...body,
      'id': id,
      'occurrenceDate': null,
      'reminders': _remindersFrom(id, body, const []),
    });
    events.add(event);
    return _json(event, 201);
  }

  http.Response _updateEvent(int id, http.Request request) {
    final index = events.indexWhere((e) => e['id'] == id);
    if (index == -1) return _json({'message': 'Etkinlik bulunamadı.'}, 404);

    final body = bodyOf(request);
    events[index] = _complete({
      ...events[index],
      ...body,
      'reminders': _remindersFrom(id, body, events[index]['reminders'] as List),
    });
    return _json(events[index]);
  }

  /// İstekte liste yoksa eski hatırlatıcılar korunur.
  List<dynamic> _remindersFrom(
    int eventId,
    Map<String, dynamic> body,
    List<dynamic> current,
  ) => switch (body['reminders']) {
    final List<dynamic> minutes => [
      for (final m in minutes) _reminder(eventId, m as int),
    ],
    _ => current,
  };

  http.Response _getEvent(int id) {
    final event = events.where((e) => e['id'] == id).firstOrNull;
    return event == null
        ? _json({'message': 'Etkinlik bulunamadı.'}, 404)
        : _json(event);
  }

  /// Gerçek API gibi filtreler; metin araması yalnızca başlığa bakar.
  http.Response _search(Uri url) {
    final query = url.queryParameters;
    final calendarIds = url.queryParametersAll['calendarId'];
    final now = DateTime.now();

    final matches = events.where(
      (e) =>
          (e['title'] as String).toLowerCase().contains(
            (query['q'] ?? '').toLowerCase(),
          ) &&
          (calendarIds?.contains('${e['calendarId']}') ?? true) &&
          (query['hasReminder'] != 'true' ||
              (e['reminders'] as List).isNotEmpty),
    );

    DateTime startOf(Map<String, dynamic> e) =>
        DateTime.parse(e['startAtUtc'] as String);
    bool isPast(Map<String, dynamic> e) =>
        !DateTime.parse(e['endAtUtc'] as String).isAfter(now);

    final past = matches.where(isPast).toList()
      ..sort((a, b) => startOf(b).compareTo(startOf(a)));
    final upcoming = matches.where((e) => !isPast(e)).toList()
      ..sort((a, b) => startOf(a).compareTo(startOf(b)));

    final page = int.parse(query['page']!);
    final size = int.parse(query['pageSize']!);

    return _json({
      'items': (query['period'] == 'Past' ? past : upcoming)
          .skip((page - 1) * size)
          .take(size)
          .toList(),
      'page': page,
      'pageSize': size,
      'upcomingCount': upcoming.length,
      'pastCount': past.length,
    });
  }

  http.Response _listReminders(Map<String, String> query) {
    final from = DateTime.parse(query['from']!);
    final to = DateTime.parse(query['to']!);

    final occurrences = [
      for (final event in events)
        for (final reminder in event['reminders'] as List)
          {
            'reminderId': reminder['id'],
            'minutesBefore': reminder['minutesBefore'],
            'isEnabled': reminder['isEnabled'],
            'remindAtUtc': DateTime.parse(event['startAtUtc'] as String)
                .subtract(Duration(minutes: reminder['minutesBefore'] as int))
                .toIso8601String(),
            'event': event,
          },
    ];

    return _json(
      [
        for (final item in occurrences)
          if (DateTime.parse(item['remindAtUtc'] as String) case final at
              when !at.isBefore(from) && at.isBefore(to))
            item,
      ]..sort(
        (a, b) =>
            (a['remindAtUtc'] as String).compareTo(b['remindAtUtc'] as String),
      ),
    );
  }

  http.Response _updateReminder(int id, http.Request request) {
    for (final event in events) {
      for (final reminder in event['reminders'] as List) {
        if (reminder['id'] == id) {
          (reminder as Map).addAll(bodyOf(request));
          return _json(reminder);
        }
      }
    }
    return _json({'message': 'Hatırlatıcı bulunamadı.'}, 404);
  }

  http.Response _deleteEvent(int id) {
    events.removeWhere((e) => e['id'] == id);
    return http.Response('', 204);
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
}

/// Uygulamayı telefon boyutunda, sahte API ile açar.
Future<SettingsController> pumpApp(
  WidgetTester tester,
  FakeApi api, {
  bool signedIn = true,
  String? storedToken,
  FakeNotifications? notifications,
  Size size = const Size(411, 914),
  double textScale = 1,
  Map<String, Object> preferences = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  FlutterSecureStorage.setMockInitialValues({
    if (signedIn) 'access_token': storedToken ?? api.token,
  });
  SharedPreferences.setMockInitialValues(preferences);

  await Dates.initialize();
  final settings = await SettingsController.load();

  await tester.pumpWidget(
    TakvimApp(
      settings: settings,
      httpClient: api.client,
      notifications: notifications ?? FakeNotifications(),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

/// Alt çubuktan görünüm değiştirir.
Future<void> openView(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip(label));
  await tester.pumpAndSettle();
}
