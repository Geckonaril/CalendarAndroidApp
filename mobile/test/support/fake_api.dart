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

  /// Gelen istekler, sırayla: "PUT /events/3?scope=This".
  final List<http.Request> requests = [];

  bool isOffline = false;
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
            request.headers['Authorization'] != 'Bearer test-token')) {
      return _json({'message': 'Yetkisiz'}, 401);
    }

    final id = int.tryParse(path.split('/').last);

    return switch ((request.method, path)) {
      (_, '/auth/login') || (_, '/auth/register') => _login(request),
      ('GET', '/auth/me') => _json(_user),
      ('GET', '/calendars') => _json(calendars),
      ('POST', '/calendars') => _createCalendar(request),
      ('PUT', '/calendars/visibility') => _setVisibility(request),
      ('GET', '/categories') => _json(categories),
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

  static const _user = {
    'userId': 1,
    'name': 'Deniz Yılmaz',
    'email': 'deniz@example.test',
    'role': 'User',
  };

  http.Response _login(http.Request request) =>
      bodyOf(request)['password'] == 'yanlis-parola'
      ? _json({'message': 'E-posta veya parola hatalı.'}, 401)
      : _json({..._user, 'token': 'test-token'});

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
  FakeNotifications? notifications,
  Size size = const Size(411, 914),
  Map<String, Object> preferences = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  FlutterSecureStorage.setMockInitialValues({
    if (signedIn) 'access_token': 'test-token',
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
