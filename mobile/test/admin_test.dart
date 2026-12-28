import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Yönetim ekranları, rol denetimi ve duyurular.
void main() {
  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
  }

  Future<void> openAdmin(WidgetTester tester, [String? section]) async {
    await openMenu(tester);
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();

    if (section != null) {
      await tester.tap(find.text(section));
      await tester.pumpAndSettle();
    }
  }

  FakeApi adminApi() => FakeApi()
    ..role = 'Admin'
    ..users.first['role'] = 'Admin';

  group('Erişim', () {
    testWidgets('kullanıcı yönetim menüsünü görmez', (tester) async {
      await pumpApp(tester, FakeApi());
      await openMenu(tester);

      expect(find.text('Ayarlar'), findsOneWidget);
      expect(find.text('Yönetim'), findsNothing);
      expect(find.text('Yönetici'), findsNothing);
    });

    testWidgets('yönetici özet sayıları görür', (tester) async {
      final api = adminApi()..addEvent('Vize');
      await pumpApp(tester, api);
      await openMenu(tester);
      expect(find.text('Yönetici'), findsOneWidget);

      await tester.tap(find.text('Yönetim'));
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      expect(find.text('1 yönetici'), findsOneWidget);
      expect(find.text('Herkese açık 2 kategori'), findsOneWidget);
    });

    testWidgets('yetkisi alınan yönetici ana ekrana döner', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester);

      api.role = 'User';
      await tester.tap(find.text('Kullanıcılar'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
      expect(find.text('Yönetici yetkin kaldırıldı.'), findsOneWidget);
      await openMenu(tester);
      expect(find.text('Yönetim'), findsNothing);
    });

    testWidgets('askıya alınan kullanıcı nedenini görür', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);

      api
        ..isSessionExpired = true
        ..sessionMessage = 'Hesabınız askıya alındı.';
      await tester.tap(find.byTooltip('Etkinliklerde ara'));
      await tester.pumpAndSettle();

      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(find.text('Hesabınız askıya alındı.'), findsOneWidget);
    });
  });

  group('Kullanıcılar', () {
    testWidgets('aranır ve filtrelenir', (tester) async {
      final api = adminApi()..users.last['isActive'] = false;
      await pumpApp(tester, api);
      await openAdmin(tester, 'Kullanıcılar');
      expect(find.byType(ListTile), findsNWidgets(3));

      await tester.enterText(find.byType(TextField), 'çelik');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('Şule Çelik'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);

      await tester.tap(find.byTooltip('Aramayı temizle'));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await tester.tap(find.text('Askıda').first);
      await tester.pumpAndSettle();
      expect(find.text('Can Demir'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);
      expect(find.text('Askıda (1)'), findsOneWidget);
    });

    testWidgets('ayrıntıdan dönünce klavye geri gelmez', (tester) async {
      await pumpApp(tester, adminApi());
      await openAdmin(tester, 'Kullanıcılar');

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.text('Şule Çelik'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.text('Can Demir'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('onaylanınca yönetici yapılır', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester, 'Kullanıcılar');
      await tester.tap(find.text('Şule Çelik'));
      await tester.pumpAndSettle();

      final toggle = find.widgetWithText(SwitchListTile, 'Yönetici yetkisi');

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(api.sent('PUT', '/admin/users'), isEmpty);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yönetici yap'));
      await tester.pumpAndSettle();

      final request = api.sent('PUT', '/admin/users').single;
      expect(request.url.path, '/api/admin/users/2/role');
      expect(api.bodyOf(request), {'role': 'Admin'});
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    });

    testWidgets('askıya alma onay ister, geri açma istemez', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester, 'Kullanıcılar');
      await tester.tap(find.text('Can Demir'));
      await tester.pumpAndSettle();

      final toggle = find.widgetWithText(SwitchListTile, 'Hesap açık');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Askıya al'));
      await tester.pumpAndSettle();
      expect(api.users.last['isActive'], isFalse);
      expect(find.text('Giriş yapamaz'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(api.users.last['isActive'], isTrue);
    });

    testWidgets('silinen kullanıcı listeden kalkar', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester, 'Kullanıcılar');
      await tester.tap(find.text('Şule Çelik'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hesabı sil'));
      await tester.pumpAndSettle();

      // Kaybedilecek veriler onaydan önce söylenir.
      expect(find.textContaining('1 takvim ve 7 etkinlikle'), findsOneWidget);

      await tester.tap(find.text('Kalıcı olarak sil'));
      await tester.pumpAndSettle();
      expect(api.sent('DELETE', '/admin/users/2'), hasLength(1));
      expect(find.text('Şule Çelik'), findsNothing);
      expect(find.text('Can Demir'), findsOneWidget);
    });

    testWidgets('yönetici kendi hesabını değiştiremez', (tester) async {
      await pumpApp(tester, adminApi());
      await openAdmin(tester, 'Kullanıcılar');
      await tester.tap(find.text('Deniz Yılmaz'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bu senin hesabın'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.text('Hesabı sil'), findsNothing);
    });
  });

  group('İçerik', () {
    testWidgets('hazır kategori eklenir ve silinir', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester, 'Hazır kategoriler');

      await tester.tap(find.text('Yeni kategori'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Kulüp');
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();

      expect(find.text('Kulüp'), findsOneWidget);
      // Kişisel kategori olarak değil, herkese açık olarak eklenir.
      expect(api.sent('POST', '/admin/categories'), hasLength(1));
      expect(api.sent('POST', '/categories'), isEmpty);

      await tester.tap(find.byTooltip('Sil').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();
      expect(find.text('Kulüp'), findsNothing);
    });

    testWidgets('duyuru yayınlanınca ana ekranda görünür', (tester) async {
      final api = adminApi();
      await pumpApp(tester, api);
      await openAdmin(tester, 'Duyurular');
      expect(find.text('Henüz duyuru yok'), findsOneWidget);

      await tester.tap(find.text('Yeni duyuru'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yayınla'));
      await tester.pumpAndSettle();
      expect(find.text('Duyuruya bir başlık ver.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Bakım');
      await tester.enterText(find.byType(TextFormField).last, 'Bu gece 02:00');
      await tester.tap(find.text('Yayınla'));
      await tester.pumpAndSettle();
      expect(find.text('Yayında'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Bu gece 02:00'), findsOneWidget);
    });

    testWidgets('kapatılan duyuru bir daha gösterilmez', (tester) async {
      final api = FakeApi()
        ..addAnnouncement('Eski duyuru')
        ..addAnnouncement('Yeni duyuru', message: 'Uzun açıklama');
      final settings = await pumpApp(tester, api);

      // Yalnızca en yenisi görünür; dokununca tamamı açılır.
      expect(find.text('Eski duyuru'), findsNothing);
      await tester.tap(find.text('Yeni duyuru'));
      await tester.pumpAndSettle();
      expect(find.text('29 Aralık 2026 Salı'), findsNothing);
      expect(find.text('28 Aralık 2026 Pazartesi'), findsOneWidget);
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Duyuruyu kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni duyuru'), findsNothing);
      expect(find.text('Eski duyuru'), findsOneWidget);
      expect(settings.dismissedAnnouncements, hasLength(1));
    });
  });
}
