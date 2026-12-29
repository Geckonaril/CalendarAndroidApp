import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/services/api_client.dart';
import 'package:takvim_mobile/services/calendar_service.dart';
import 'package:takvim_mobile/services/category_service.dart';
import 'package:takvim_mobile/services/event_service.dart';
import 'package:takvim_mobile/services/reminder_service.dart';
import 'package:takvim_mobile/services/session_store.dart';
import 'package:takvim_mobile/state/calendar_store.dart';
import 'package:takvim_mobile/utils/dates.dart';

import 'support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = Dates.today();
  late FakeApi api;
  late CalendarStore store;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-token'});

    api = FakeApi();
    final client = ApiClient(session: SessionStore(), client: api.client);
    store = CalendarStore(
      events: EventService(client),
      calendars: CalendarService(client),
      categories: CategoryService(client),
      reminders: ReminderService(client),
    );
  });

  Future<void> watch(DateTime day) async {
    store.watch(day, day);
    await pumpEventQueue();
  }

  test('yalnızca eksik aylar istenir', () async {
    await watch(today);
    await watch(today);
    expect(api.sent('GET', '/events'), hasLength(1));

    // Komşu aya geçince önceki, şimdiki ve sonraki aydan
    // yalnızca sonuncusu eksiktir.
    await watch(DateTime(today.year, today.month + 1));

    final query = api.sent('GET', '/events').last.url.queryParameters;
    expect(
      DateTime.parse(query['from']!).toLocal(),
      DateTime(today.year, today.month + 2),
    );
    expect(
      DateTime.parse(query['to']!).toLocal(),
      DateTime(today.year, today.month + 3),
    );
  });

  test('resmî tatiller etkinlik sayısına katılmaz', () async {
    final newYear = DateTime(today.year + 1);
    api.addEvent('Kahvaltı', day: Dates.daysBetween(today, newYear));
    await watch(newYear);

    expect(store.eventsOn(newYear).map((e) => e.title), [
      'Yılbaşı',
      'Kahvaltı',
    ]);
    expect(store.eventCountOn(newYear), 1);

    store.showHolidays = false;
    expect(store.eventsOn(newYear).single.title, 'Kahvaltı');
  });

  test('iki aya yayılan etkinlik her gününde bir kez görünür', () async {
    final lastOfMonth = DateTime(today.year, today.month + 1, 0);
    api.addEvent(
      'Gezi',
      day: Dates.daysBetween(today, lastOfMonth) - 1,
      isAllDay: true,
      spanDays: 4,
    );
    await watch(today);
    store.showHolidays = false;

    List<String> titles(int offset) => store
        .eventsOn(Dates.addDays(lastOfMonth, offset))
        .map((e) => e.title)
        .toList();

    expect(titles(-2), isEmpty);
    for (final offset in [-1, 0, 1, 2]) {
      expect(titles(offset), ['Gezi'], reason: '$offset');
    }
    expect(titles(3), isEmpty);
  });

  test('saati çakışan etkinlikler bulunur', () async {
    final edited = api.addEvent('Düzenlenen', hour: 10);
    api
      ..addEvent('Çakışan', hour: 10, minute: 30)
      ..addEvent('Hemen sonra', hour: 11)
      ..addEvent('Hemen önce', hour: 9)
      ..addEvent('Tatil', isAllDay: true);

    final conflicts = await store.findConflicts(
      DateTime(today.year, today.month, today.day, 10),
      DateTime(today.year, today.month, today.day, 11),
      exceptId: edited,
    );

    expect(conflicts.map((e) => e.title), ['Çakışan']);
  });

  test('bağlantı kopunca eldeki etkinlikler korunur', () async {
    api.addEvent('Toplantı');
    await watch(today);

    api.isOffline = true;
    await store.refresh();
    expect(store.error, contains('Sunucuya ulaşılamıyor'));
    expect(store.eventsOn(today).map((e) => e.title), contains('Toplantı'));

    api.isOffline = false;
    await store.refresh();
    expect(store.error, isNull);
  });

  test('kaydedilemeyen taşıma eski yerine döner', () async {
    api.addEvent('Toplantı', hour: 10);
    await watch(today);

    final event = store.eventsOn(today).firstWhere((e) => !e.isHoliday);
    final moved = event.moveTo(
      event.start.add(const Duration(hours: 2)),
      event.end.add(const Duration(hours: 2)),
    );

    api.isOffline = true;
    final saving = store.moveEvent(event, moved);
    expect(store.eventsOn(today).any((e) => e.start == moved.start), isTrue);

    await expectLater(saving, throwsA(isA<ConnectionException>()));
    expect(store.eventsOn(today).any((e) => e.start == event.start), isTrue);
    expect(store.eventsOn(today).any((e) => e.start == moved.start), isFalse);
  });
}
