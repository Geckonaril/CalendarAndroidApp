import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/utils/dates.dart';
import 'package:takvim_mobile/views/month_view.dart';
import 'package:takvim_mobile/views/time_grid_blocks.dart';
import 'package:takvim_mobile/views/time_grid_view.dart';
import 'package:takvim_mobile/widgets/event_card.dart';

import 'support/fake_api.dart';

/// Uygulamanın sahte API ile uçtan uca denenmesi.
void main() {
  group('Oturum', () {
    testWidgets('giriş yapılınca takvim açılır', (tester) async {
      final api = FakeApi()..addEvent('Vize');
      await pumpApp(tester, api, signedIn: false);

      expect(find.text('Giriş Yap'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'a@b.test');
      await tester.enterText(find.byType(TextFormField).last, 'dogru-parola');
      await tester.tap(find.text('Giriş Yap'));
      await tester.pumpAndSettle();

      expect(find.text('Vize'), findsOneWidget);
    });

    testWidgets('hatalı parolada API mesajı formda gösterilir', (tester) async {
      await pumpApp(tester, FakeApi(), signedIn: false);

      await tester.enterText(find.byType(TextFormField).first, 'a@b.test');
      await tester.enterText(find.byType(TextFormField).last, 'yanlis-parola');
      await tester.tap(find.text('Giriş Yap'));
      await tester.pumpAndSettle();

      expect(find.text('E-posta veya parola hatalı.'), findsOneWidget);
    });

    testWidgets('kayıt formu alanları doğrular', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api, signedIn: false);

      await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hesap Oluştur'));
      await tester.pumpAndSettle();

      expect(find.text('Adın en az 2 karakter olmalı.'), findsOneWidget);
      expect(find.text('Geçerli bir e-posta adresi gir.'), findsOneWidget);
      expect(api.requests, isEmpty);
    });

    testWidgets('oturum düşünce giriş ekranına dönülür', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      api.isSessionExpired = true;
      await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Takvimleri yönet'));
      await tester.pumpAndSettle();

      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(find.textContaining('Oturum süresi doldu'), findsOneWidget);
    });

    testWidgets('açılışta API yoksa yeniden denenebilir', (tester) async {
      final api = FakeApi()..isOffline = true;
      await pumpApp(tester, api);

      expect(find.text('Sunucuya ulaşılamıyor'), findsOneWidget);

      api.isOffline = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
    });
  });

  group('Görünümler', () {
    testWidgets('etkinlik her görünümde yer alır', (tester) async {
      final api = FakeApi()..addEvent('Vize', hour: 10, location: 'Amfi 3');
      await pumpApp(tester, api);

      expect(find.byType(EventCard), findsOneWidget);

      for (final view in ['Hafta', '3 Gün', 'Gün']) {
        await openView(tester, view);
        expect(find.byType(TimedEventBlock), findsOneWidget, reason: view);
      }

      await openView(tester, 'Ajanda');
      expect(find.widgetWithText(EventCard, 'Vize'), findsOneWidget);
    });

    testWidgets('ay görünümünde güne dokununca listesi açılır', (tester) async {
      // Seçilecek gün, bugünle aynı ayın içinde kalsın.
      final today = Dates.today();
      final offset = today.day > 15 ? -3 : 3;
      final target = Dates.addDays(today, offset);

      final api = FakeApi()
        ..addEvent('Bugünkü')
        ..addEvent('Başka gün', day: offset);
      await pumpApp(tester, api);

      expect(find.text('Bugünkü'), findsOneWidget);
      expect(find.text('Başka gün'), findsNothing);

      await tester.tap(
        find.bySemanticsLabel('${Dates.dayMonthWeekday(target)}, 1 etkinlik'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Başka gün'), findsOneWidget);
      expect(find.text('Bugünkü'), findsNothing);
    });

    testWidgets('ay ızgarası aşağı çekilince başlıklar görünür', (
      tester,
    ) async {
      final api = FakeApi()..addEvent('Uzun gezi', isAllDay: true, spanDays: 1);
      await pumpApp(tester, api);

      expect(find.text('Uzun gezi'), findsOneWidget); // listedeki kart

      await tester.drag(find.byType(EventCard), const Offset(0, 400));
      await tester.pumpAndSettle();

      // Liste ekranın altına indi, başlık ızgaraya yazıldı.
      expect(find.byType(EventCard), findsNothing);
      expect(find.text('Uzun gezi'), findsOneWidget);

      // Yukarı çekince önce ay, sonra hafta hâline döner.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.byType(EventCard).hitTestable(), findsOneWidget);

      final monthTop = tester.getTopLeft(find.byType(EventCard)).dy;
      await tester.drag(find.byType(EventCard), const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(EventCard)).dy,
        lessThan(monthTop - 150),
      );
    });

    testWidgets('yana kaydırınca sonraki aya geçilir, "bugün" geri getirir', (
      tester,
    ) async {
      await pumpApp(tester, FakeApi());

      final today = Dates.today();
      final next = DateTime(today.year, today.month + 1);

      await tester.fling(
        find.byType(PageView).first,
        const Offset(-300, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(Dates.monthName(next)), findsWidgets);

      await tester.tap(find.byTooltip('Bugüne git'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Bugün'), findsOneWidget);
    });

    testWidgets('günden geri gelince önceki görünüme dönülür', (tester) async {
      await pumpApp(tester, FakeApi());

      // Seçili güne yeniden dokunmak gün görünümünü açar.
      await tester.tap(
        find.bySemanticsLabel(
          RegExp('^${Dates.dayMonthWeekday(Dates.today())}'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TimeGridView), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MonthView), findsOneWidget);
    });

    testWidgets('yükleme hatası uyarı şeridinde gösterilir', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      api.isOffline = true;
      for (var i = 0; i < 2; i++) {
        await tester.fling(
          find.byType(PageView).first,
          const Offset(-300, 0),
          1200,
        );
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('Sunucuya ulaşılamıyor'), findsOneWidget);

      api.isOffline = false;
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sunucuya ulaşılamıyor'), findsNothing);
    });

    testWidgets('yıl ekranından ay seçilir', (tester) async {
      await pumpApp(tester, FakeApi());

      final now = DateTime.now();
      final target = DateTime(now.year, now.month == 6 ? 7 : 6);

      await tester.tap(find.text(Dates.monthName(now)));
      await tester.pumpAndSettle();
      expect(find.text('${now.year}'), findsOneWidget);

      await tester.tap(find.text(Dates.monthName(target)));
      await tester.pumpAndSettle();

      expect(find.text(Dates.monthName(target)), findsOneWidget);
      expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
    });

    testWidgets('mini takvimden seçilen güne gidilir', (tester) async {
      await pumpApp(tester, FakeApi());
      await openView(tester, 'Ajanda');

      final now = DateTime.now();
      await tester.tap(find.text(Dates.monthName(now)));
      await tester.pumpAndSettle();

      final day = now.day == 15 ? 16 : 15;
      await tester.tap(find.text('$day').first);
      await tester.pumpAndSettle();

      final target = DateTime(now.year, now.month, day);
      expect(
        find.bySemanticsLabel(
          '${Dates.dayMonthWeekday(target)}, gün görünümünü aç',
        ),
        findsOneWidget,
      );
    });

    testWidgets('dar ekranda ve büyük yazıda taşma olmaz', (tester) async {
      final api = FakeApi()
        ..addEvent('Çok uzun başlıklı bir etkinlik', location: 'Uzak bir yer')
        ..addEvent('Çakışan etkinlik', hour: 10, minute: 15)
        ..addEvent('Tüm gün süren etkinlik', isAllDay: true, spanDays: 3);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpApp(tester, api, size: const Size(320, 568));

      for (final view in ['Hafta', '3 Gün', 'Gün', 'Ajanda', 'Ay']) {
        await openView(tester, view);
        expect(tester.takeException(), isNull, reason: view);
      }
    });
  });

  group('Etkinlik işlemleri', () {
    testWidgets('yeni etkinlik oluşturulur ve listede görünür', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();

      // Başlık boşken kaydedilmez.
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Etkinliğe bir başlık ver.'), findsOneWidget);
      expect(api.sent('POST', '/events'), isEmpty);

      await tester.enterText(find.byType(TextFormField).first, 'Kütüphane');
      await tester.tap(find.text('Spor'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      final body = api.bodyOf(api.sent('POST', '/events').single);
      expect(body['title'], 'Kütüphane');
      expect(body['categoryId'], 2);
      expect(body['calendarId'], 1);
      expect(body['colorHex'], isNull);

      expect(find.text('Kütüphane'), findsOneWidget);
      expect(find.text('Etkinlik oluşturuldu'), findsOneWidget);
    });

    testWidgets('gizli takvime eklenince göstermek önerilir', (tester) async {
      final api = FakeApi();
      api.calendars.first['isVisible'] = false;
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Gizli iş');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Gizli iş'), findsNothing);
      expect(find.textContaining('“Kişisel” takvimi gizli'), findsOneWidget);

      await tester.tap(find.text('Göster'));
      await tester.pumpAndSettle();
      expect(find.text('Gizli iş'), findsOneWidget);
    });

    testWidgets('tekrar kuralı forma ve isteğe yansır', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Koşu');

      await tester.tap(find.text('Tekrarlanmaz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Her gün'));
      await tester.pumpAndSettle();

      expect(find.text('Her gün'), findsOneWidget);
      expect(find.text('Süresiz tekrarlanır'), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      final body = api.bodyOf(api.sent('POST', '/events').single);
      expect(body['recurrence'], {
        'frequency': 'Daily',
        'interval': 1,
        'weekdays': <int>[],
        'until': null,
      });
    });

    testWidgets('kaydedilmemiş değişiklikte çıkış onay ister', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Yarım');
      await tester.pump();

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Değişiklikler silinsin mi?'), findsOneWidget);

      await tester.tap(find.text('Sil ve çık'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
    });

    testWidgets('silme geri alınabilir; alınmazsa API ye gider', (
      tester,
    ) async {
      final api = FakeApi()..addEvent('Toplantı');
      await pumpApp(tester, api);

      Future<void> deleteFromDetails() async {
        await tester.tap(find.text('Toplantı'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Sil'));
        await tester.pumpAndSettle();
      }

      await deleteFromDetails();
      expect(find.text('Toplantı'), findsNothing);

      await tester.tap(find.text('Geri al'));
      await tester.pumpAndSettle();
      expect(find.text('Toplantı'), findsOneWidget);
      expect(api.sent('DELETE', '/events'), isEmpty);

      await deleteFromDetails();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(api.sent('DELETE', '/events'), hasLength(1));
      expect(find.text('Toplantı'), findsNothing);
    });

    testWidgets('art arda silinen etkinliklerin hepsi API ye gider', (
      tester,
    ) async {
      final api = FakeApi()
        ..addEvent('Bir', hour: 9)
        ..addEvent('İki', hour: 11)
        ..addEvent('Üç', hour: 13);
      await pumpApp(tester, api);

      for (final title in ['Bir', 'İki', 'Üç']) {
        await tester.tap(find.text(title));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byTooltip('Sil'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(api.events, isEmpty);
      expect(api.sent('DELETE', '/events'), hasLength(3));
    });

    testWidgets('seride değişikliğin kapsamı sorulur', (tester) async {
      final api = FakeApi();
      final id = api.addEvent(
        'Ders',
        recurrence: {
          'frequency': 'Daily',
          'interval': 1,
          'weekdays': <int>[],
          'until': null,
        },
      );
      await pumpApp(tester, api);

      await tester.tap(find.text('Ders'));
      await tester.pumpAndSettle();
      expect(find.text('Her gün'), findsOneWidget);

      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Ders (yeni)');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yalnızca bu etkinlik'));
      await tester.pumpAndSettle();

      final request = api.sent('PUT', '/events').single;
      expect(request.url.path, '/api/events/$id');
      expect(request.url.queryParameters['scope'], 'This');
      expect(
        request.url.queryParameters['occurrenceDate'],
        Dates.today().toIso8601String().substring(0, 10),
      );
    });

    testWidgets('haftalık seride tek etkinlik başka güne alınabilir', (
      tester,
    ) async {
      final today = Dates.today();
      final api = FakeApi()
        ..addEvent(
          'Ders',
          recurrence: {
            'frequency': 'Weekly',
            'interval': 1,
            'weekdays': [today.weekday],
            'until': null,
          },
        );
      await pumpApp(tester, api);

      await tester.tap(find.text('Ders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettle();

      // Aynı ayın içinde komşu bir güne taşınır.
      final target = Dates.addDays(today, today.day == 1 ? 1 : -1);
      await tester.tap(find.text(Dates.mediumWithWeekday(today)).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('${target.day}').last);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text(Dates.mediumWithWeekday(target)), findsNWidgets(2));

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Yalnızca bu etkinlik'), findsOneWidget);

      await tester.tap(find.text('Serideki tüm etkinlikler'));
      await tester.pumpAndSettle();

      // Tüm seri seçilirse tekrar günü de yeni güne kayar.
      final request = api.sent('PUT', '/events').single;
      expect(request.url.queryParameters['scope'], 'All');
      final body = api.bodyOf(request);
      expect((body['recurrence'] as Map)['weekdays'], [target.weekday]);
    });

    testWidgets('API hatasında form açık kalır ve mesaj gösterilir', (
      tester,
    ) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await tester.tap(find.byTooltip('Yeni etkinlik'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Kaybolma');

      api.isOffline = true;
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sunucuya ulaşılamıyor'), findsOneWidget);
      expect(find.text('Kaybolma'), findsOneWidget);
      expect(find.text('Yeni etkinlik'), findsOneWidget);
    });
  });

  group('Saat ızgarası', () {
    testWidgets('boş saate dokununca o saatle form açılır', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api, preferences: {'default_view': 'day'});

      await tester.tapAt(tester.getCenter(find.byType(SingleChildScrollView)));
      await tester.pumpAndSettle();

      final draft = tester.widget<DraftBlock>(find.byType(DraftBlock));
      expect(draft.start.minute % 30, 0);

      await tester.tap(find.byType(DraftBlock));
      await tester.pumpAndSettle();

      final start = Dates.time(draft.start);
      final end = Dates.time(draft.start.add(const Duration(hours: 1)));
      expect(find.text(start), findsOneWidget);
      expect(find.text(end), findsOneWidget);
    });

    testWidgets('etkinlik sürüklenince 15 dakikalık adımla taşınır', (
      tester,
    ) async {
      final now = DateTime.now();
      final hour = now.hour.clamp(2, 20);
      final api = FakeApi()..addEvent('Taşınan', hour: hour);
      await pumpApp(tester, api, preferences: {'default_view': 'day'});

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(TimedEventBlock)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      // 60 dp = 1 saat; 88 dp en yakın çeyreğe, 90 dakikaya yuvarlanır.
      await gesture.moveBy(const Offset(0, 44));
      await gesture.moveBy(const Offset(0, 44));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final body = api.bodyOf(api.sent('PUT', '/events').single);
      final start = DateTime.parse(body['startAtUtc'] as String).toLocal();
      expect((start.hour, start.minute), (hour + 1, 30));
      expect(find.textContaining('Taşındı:'), findsOneWidget);

      // Geri alınca eski saatine döner.
      await tester.tap(find.text('Geri al'));
      await tester.pumpAndSettle();
      final undo = api.bodyOf(api.sent('PUT', '/events').last);
      expect(DateTime.parse(undo['startAtUtc'] as String).toLocal().hour, hour);
    });

    testWidgets('iki parmakla saat aralığı yakınlaşır', (tester) async {
      final api = FakeApi()..addEvent('Ölçü', hour: DateTime.now().hour);
      await pumpApp(tester, api, preferences: {'default_view': 'day'});

      double heightOf() =>
          tester.getSize(find.byType(TimedEventBlock).first).height;
      final before = heightOf();

      final center = tester.getCenter(find.byType(SingleChildScrollView));
      final first = await tester.startGesture(center - const Offset(0, 60));
      final second = await tester.startGesture(center + const Offset(0, 60));
      await first.moveBy(const Offset(0, -45));
      await second.moveBy(const Offset(0, 45));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();

      expect(heightOf(), greaterThan(before * 1.5));
    });
  });

  group('Takvimler ve ayarlar', () {
    Future<void> openDrawer(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
      await tester.pumpAndSettle();
    }

    testWidgets('takvim gizlenince etkinlikleri de gizlenir', (tester) async {
      final api = FakeApi()
        ..addEvent('Kişisel iş')
        ..addEvent('Ders', calendarId: 2, hour: 12);
      await pumpApp(tester, api);

      await openDrawer(tester);
      await tester.tap(find.text('Okul'));
      await tester.pumpAndSettle();

      final request = api.sent('PUT', '/calendars/visibility').single;
      expect(api.bodyOf(request)['visibleCalendarIds'], [1]);

      await tester.tapAt(const Offset(400, 400));
      await tester.pumpAndSettle();
      expect(find.text('Kişisel iş'), findsOneWidget);
      expect(find.text('Ders'), findsNothing);
    });

    testWidgets('yalnızca bir takvim gösterilebilir', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await openDrawer(tester);
      await tester.tap(find.byTooltip('Yalnızca bunu göster').last);
      await tester.pumpAndSettle();

      expect(api.calendars.map((c) => c['isVisible']), [false, true]);

      await tester.tap(find.text('Tümünü göster'));
      await tester.pumpAndSettle();
      expect(api.calendars.map((c) => c['isVisible']), [true, true]);
    });

    testWidgets('takvim oluşturma ve ad çakışması', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      await openDrawer(tester);
      await tester.tap(find.text('Yeni takvim'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'Okul');
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();
      expect(find.textContaining('zaten var'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Staj');
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();
      expect(find.text('Staj'), findsOneWidget);
    });

    testWidgets('takvim silinirken etkinlik sayısı söylenir', (tester) async {
      final api = FakeApi();
      api.calendars.last['eventCount'] = 4;
      await pumpApp(tester, api);

      await openDrawer(tester);
      await tester.tap(find.text('Takvimleri yönet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Seçenekler').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();

      expect(find.textContaining('4 etkinlik kalıcı olarak'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();
      expect(api.calendars, hasLength(1));
      expect(find.text('Okul'), findsNothing);
    });

    testWidgets('haftanın ilk günü ızgaraya yansır', (tester) async {
      final settings = await pumpApp(tester, FakeApi());

      expect(
        tester.getCenter(find.text('Pzt')).dx,
        lessThan(tester.getCenter(find.text('Paz')).dx),
      );

      settings.firstWeekday = DateTime.sunday;
      await tester.pumpAndSettle();

      expect(
        tester.getCenter(find.text('Paz')).dx,
        lessThan(tester.getCenter(find.text('Pzt')).dx),
      );
    });

    testWidgets('menü açıkken geri hareketi menüyü kapatır', (tester) async {
      await pumpApp(tester, FakeApi());
      await openDrawer(tester);
      expect(find.text('Çıkış yap'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Çıkış yap'), findsNothing);
      expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
    });
  });
}
