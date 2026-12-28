import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/utils/dates.dart';
import 'package:takvim_mobile/widgets/event_card.dart';

import 'support/fake_api.dart';
import 'support/fake_notifications.dart';

/// Arama, etkinlik listesi, hatırlatıcılar ve bildirimler.
void main() {
  Future<void> openMenu(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester, [String title = 'Vize']) async {
    await tester.tap(find.byTooltip('Yeni etkinlik'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, title);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
  }

  group('Arama ve liste', () {
    testWidgets('yazdıkça arar, silinince tümü döner', (tester) async {
      final api = FakeApi()
        ..addEvent('Vize', day: 3)
        ..addEvent('Diş randevusu', day: 4);
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Etkinliklerde ara'));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'vi');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), 'vize');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));

      expect(find.widgetWithText(EventCard, 'Vize'), findsOneWidget);
      expect(find.byType(EventCard), findsOneWidget);
      // Ara harfler için ayrı istek gönderilmez.
      expect(
        api
            .sent('GET', '/events/search')
            .map((r) => r.url.queryParameters['q']),
        [null, 'vize'],
      );

      await tester.tap(find.byTooltip('Aramayı temizle'));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard), findsNWidgets(2));
    });

    testWidgets('geçmiş sonuç varsa oraya geçiş önerilir', (tester) async {
      final api = FakeApi()..addEvent('Eski sınav', day: -5);
      await pumpApp(tester, api);
      await openMenu(tester, 'Etkinliklerim');

      expect(find.text('Yaklaşan etkinliğin yok'), findsOneWidget);
      expect(find.text('Geçmiş (1)'), findsOneWidget);

      await tester.tap(find.text('Geçmişteki 1 etkinliği göster'));
      await tester.pumpAndSettle();
      expect(find.text('Eski sınav'), findsOneWidget);
    });

    testWidgets('takvim ve hatırlatıcı filtreleri birlikte uygulanır', (
      tester,
    ) async {
      final api = FakeApi()
        ..addEvent('Ders', day: 1, calendarId: 2, reminders: [10])
        ..addEvent('Ödev', day: 1, calendarId: 2)
        ..addEvent('Spor', day: 1, reminders: [10]);
      await pumpApp(tester, api);
      await openMenu(tester, 'Etkinliklerim');

      await tester.tap(find.text('Takvim'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Okul'));
      await tester.pump();
      await tester.tap(find.text('Uygula'));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard), findsNWidgets(2));

      final filters = find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      );
      await tester.dragUntilVisible(
        find.text('Tekrarlayan'),
        filters,
        const Offset(-150, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hatırlatıcılı'));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard), findsOneWidget);
      expect(find.text('Ders'), findsOneWidget);

      await tester.drag(filters, const Offset(900, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Temizle'));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard), findsNWidgets(3));
    });

    testWidgets('kaydırınca sonraki sayfa yüklenir', (tester) async {
      final api = FakeApi();
      for (var day = 1; day <= 40; day++) {
        api.addEvent('Etkinlik $day', day: day);
      }
      await pumpApp(tester, api);
      await openMenu(tester, 'Etkinliklerim');
      expect(find.text('Yaklaşan (40)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Etkinlik 40'),
        400,
        scrollable: find
            .ancestor(
              of: find.byType(EventCard).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final pages = api
          .sent('GET', '/events/search')
          .map((r) => r.url.queryParameters['page']);
      expect(pages, ['1', '2']);

      // Listenin sonunda silme yapılınca başa dönülmez.
      await tester.tap(find.text('Etkinlik 40'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sil'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Yaklaşan (39)'), findsOneWidget);
      expect(find.text('Etkinlik 39'), findsOneWidget);
    });

    testWidgets('listeden silinen etkinlik hemen kalkar', (tester) async {
      final api = FakeApi()
        ..addEvent('Vize', day: 3)
        ..addEvent('Final', day: 4);
      await pumpApp(tester, api);
      await openMenu(tester, 'Etkinliklerim');

      await tester.tap(find.text('Vize'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.widgetWithText(EventCard, 'Vize'), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Yaklaşan (1)'), findsOneWidget);
    });

    testWidgets('bağlantı yoksa yeniden denenebilir', (tester) async {
      final api = FakeApi()..addEvent('Vize', day: 3);
      await pumpApp(tester, api);

      api.isOffline = true;
      await tester.tap(find.byTooltip('Etkinliklerde ara'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sunucuya ulaşılamıyor'), findsOneWidget);

      api.isOffline = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Vize'), findsOneWidget);
    });
  });

  group('Etkinlik formunda hatırlatıcı', () {
    testWidgets('varsayılan hatırlatıcı eklenir ve bildirim kurulur', (
      tester,
    ) async {
      final api = FakeApi();
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);
      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();

      expect(find.text('30 dakika önce'), findsOneWidget);

      // İkinci hatırlatıcı eklenir, başa sıralanır.
      await tester.enterText(find.byType(TextFormField).first, 'Vize');
      await tester.tap(find.text('Hatırlatıcı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10 dakika önce'));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await save(tester);

      final body = api.bodyOf(api.sent('POST', '/events').single);
      expect(body['reminders'], [10, 30]);
      expect(notifications.scheduled.every((n) => n.title == 'Vize'), isTrue);
    });

    testWidgets('kaldırılan hatırlatıcı boş liste olarak gönderilir', (
      tester,
    ) async {
      final api = FakeApi();
      final notifications = FakeNotifications()..allowed = false;
      await pumpApp(tester, api, notifications: notifications);
      await openEditor(tester);

      await tester.tap(find.byTooltip('Hatırlatıcıyı kaldır'));
      await tester.pumpAndSettle();
      await save(tester);

      final body = api.bodyOf(api.sent('POST', '/events').single);
      expect(body['reminders'], isEmpty);
      expect(notifications.permissionRequests, 0);
    });

    testWidgets('tüm gün seçilince hatırlatıcı uyarlanır', (tester) async {
      await pumpApp(tester, FakeApi());
      await openEditor(tester);

      await tester.tap(find.text('Tüm gün'));
      await tester.pumpAndSettle();
      expect(find.text('Aynı gün 09:00'), findsOneWidget);
      expect(find.text('30 dakika önce'), findsNothing);

      await tester.tap(find.text('Tüm gün'));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('30 dakika önce'), findsOneWidget);
    });

    testWidgets('özel hatırlatıcı doğrulanır', (tester) async {
      await pumpApp(tester, FakeApi());
      await openEditor(tester);

      await tester.tap(find.text('Hatırlatıcı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Özel…'));
      await tester.pumpAndSettle();

      final amount = find.byType(TextField).last;
      await tester.enterText(amount, '5');
      await tester.tap(find.text('Hafta').last);
      await tester.pumpAndSettle();
      expect(find.text('En fazla 4 hafta önce.'), findsOneWidget);

      await tester.enterText(amount, '3');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ekle'));
      await tester.pumpAndSettle();
      expect(find.text('3 hafta önce'), findsOneWidget);
    });

    testWidgets('izin yalnızca ilk hatırlatıcıda bir kez istenir', (
      tester,
    ) async {
      final notifications = FakeNotifications()
        ..allowed = false
        ..willAllow = false;
      await pumpApp(tester, FakeApi(), notifications: notifications);
      expect(notifications.permissionRequests, 0);

      await openEditor(tester);
      await save(tester);
      expect(notifications.permissionRequests, 1);

      // Reddedildi: tekrar sorulmaz, formda açma düğmesi çıkar.
      await openEditor(tester, 'İkinci');
      expect(find.textContaining('Bildirimler kapalı'), findsOneWidget);
      await save(tester);
      expect(notifications.permissionRequests, 1);
    });
  });

  group('Tarih ve saat doğrulaması', () {
    testWidgets('aynı saatteki etkinlik haber verilir', (tester) async {
      final now = DateTime.now();
      final api = FakeApi()
        ..addEvent(
          'Toplantı',
          hour: (now.hour + 1).clamp(0, 23),
          durationMinutes: 45,
        );
      await pumpApp(tester, api);
      await openEditor(tester);

      expect(find.textContaining('Aynı saatte: Toplantı'), findsOneWidget);
    });

    testWidgets('bitiş başlangıçtan önceyse kaydedilmez', (tester) async {
      final api = FakeApi()..addEvent('Gezi', isAllDay: true);
      await pumpApp(tester, api);
      await openEditor(tester);

      // Bitiş, bir önceki aya alınır.
      final today = Dates.today();
      await tester.tap(find.text(Dates.mediumWithWeekday(today)).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Önceki ay'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();

      expect(find.text('Bitiş, başlangıçtan önce olamaz.'), findsOneWidget);
      await save(tester);
      expect(api.sent('POST', '/events'), isEmpty);
      expect(find.text('Yeni etkinlik'), findsOneWidget);
    });
  });

  group('Bildirimler', () {
    testWidgets('açılışta kurulur, etkinlik silinince kalkar', (tester) async {
      final api = FakeApi()
        ..addEvent('Vize', day: 2, reminders: [30, 1440])
        ..addEvent('Hatırlatıcısız', day: 2);
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);

      expect(notifications.scheduled, hasLength(2));
      expect(notifications.scheduled.first.body, startsWith('Yarın, 10:00'));

      await openMenu(tester, 'Etkinliklerim');
      await tester.tap(find.text('Vize'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sil'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(notifications.scheduled, isEmpty);
    });

    testWidgets('bağlantı yokken kurulu bildirimler korunur', (tester) async {
      final api = FakeApi()..addEvent('Vize', day: 2, reminders: [30]);
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);

      api.isOffline = true;
      await openMenu(tester, 'Hatırlatıcılar');
      await tester.fling(find.text('Vize'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(notifications.scheduled, hasLength(1));
    });

    testWidgets('dokununca etkinliğin ayrıntıları açılır', (tester) async {
      final api = FakeApi();
      final id = api.addEvent('Vize', day: 40, location: 'Amfi 3');
      final notifications = FakeNotifications()
        ..opened.value = (eventId: id, occurrenceDate: null);

      // Uygulama bildirimle açıldı.
      await pumpApp(tester, api, notifications: notifications);
      expect(find.text('Amfi 3'), findsOneWidget);
      expect(find.text('Düzenle'), findsOneWidget);
      expect(notifications.opened.value, isNull);

      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();

      // Silinmiş bir etkinliğin bildirimi.
      notifications.opened.value = (eventId: 9999, occurrenceDate: null);
      await tester.pumpAndSettle();
      expect(find.text('Etkinlik bulunamadı.'), findsOneWidget);
    });

    testWidgets('hatırlatıcı listeden kapatılır', (tester) async {
      final api = FakeApi()..addEvent('Vize', day: 2, reminders: [30]);
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);
      await openMenu(tester, 'Hatırlatıcılar');

      expect(find.text('09:30'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      final body = api.bodyOf(api.sent('PUT', '/reminders').single);
      expect(body, {'minutesBefore': 30, 'isEnabled': false});
      expect(notifications.scheduled, isEmpty);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    });

    testWidgets('ayarlardan kapatılınca kaldırılır, açılınca kurulur', (
      tester,
    ) async {
      final api = FakeApi()..addEvent('Vize', day: 2, reminders: [30]);
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);
      await openMenu(tester, 'Ayarlar');

      final toggle = find.widgetWithText(
        SwitchListTile,
        'Etkinlik bildirimleri',
      );
      await tester.scrollUntilVisible(toggle, 200);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(notifications.scheduled, isEmpty);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(notifications.scheduled, hasLength(1));

      await tester.scrollUntilVisible(
        find.text('Deneme bildirimi gönder'),
        200,
      );
      await tester.tap(find.text('Deneme bildirimi gönder'));
      await tester.pumpAndSettle();
      expect(notifications.samplesShown, 1);
    });

    testWidgets('çıkış yapınca bildirimler kaldırılır', (tester) async {
      final api = FakeApi()..addEvent('Vize', day: 2, reminders: [30]);
      final notifications = FakeNotifications();
      await pumpApp(tester, api, notifications: notifications);
      expect(notifications.scheduled, hasLength(1));

      await openMenu(tester, 'Çıkış yap');
      await tester.tap(find.widgetWithText(FilledButton, 'Çıkış yap'));
      await tester.pumpAndSettle();

      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(notifications.scheduled, isEmpty);
    });
  });
}
