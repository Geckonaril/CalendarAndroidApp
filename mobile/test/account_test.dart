import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/services/token_info.dart';

import 'support/fake_api.dart';
import 'support/fake_notifications.dart';

/// Hesap ekranı, oturumun yenilenmesi ve parola sıfırlama.
void main() {
  Future<void> openAccount(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deniz Yılmaz'));
    await tester.pumpAndSettle();
    expect(find.text('Hesabım'), findsOneWidget);
  }

  String tokenExpiringIn(Duration duration) {
    String encode(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

    final expiry = DateTime.now().add(duration).millisecondsSinceEpoch ~/ 1000;
    return '${encode({'alg': 'HS256'})}.${encode({'exp': expiry})}.imza';
  }

  test('token süresi okunur, bozuk token hata vermez', () {
    final expiry = tokenExpiry(tokenExpiringIn(const Duration(days: 3)))!;
    expect(expiry.difference(DateTime.now()).inHours, inInclusiveRange(71, 72));
    expect(tokenExpiry('bozuk'), isNull);
    expect(tokenExpiry(''), isNull);
  });

  testWidgets('süresi azalan oturum açılışta yenilenir', (tester) async {
    final api = FakeApi()..token = tokenExpiringIn(const Duration(days: 5));
    await pumpApp(tester, api);

    expect(api.sent('POST', '/auth/refresh'), hasLength(1));
    // Sonraki istekler yeni tokenla gider, oturum açık kalır.
    expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
  });

  testWidgets('yeni oturum gereksiz yere yenilenmez', (tester) async {
    final api = FakeApi()..token = tokenExpiringIn(const Duration(days: 29));
    await pumpApp(tester, api);
    expect(api.sent('POST', '/auth/refresh'), isEmpty);
  });

  testWidgets('ad değişince menüde de güncellenir', (tester) async {
    await pumpApp(tester, FakeApi());
    await openAccount(tester);

    await tester.tap(find.text('Adını değiştir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'A');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Adın en az 2 karakter olmalı.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Deniz Kaya');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Deniz Kaya'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
    expect(find.text('Deniz Kaya'), findsOneWidget);
  });

  testWidgets('parola değişince bu cihazda oturum açık kalır', (tester) async {
    final api = FakeApi();
    await pumpApp(tester, api);
    await openAccount(tester);

    await tester.tap(find.text('Parolanı değiştir'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);

    await tester.enterText(fields.first, 'yanlis');
    await tester.enterText(fields.last, 'kisa');
    await tester.tap(find.text('Değiştir'));
    await tester.pumpAndSettle();
    expect(find.text('En az 10 karakter kullan.'), findsOneWidget);

    await tester.enterText(fields.last, 'yepyeni-parola');
    await tester.tap(find.text('Değiştir'));
    await tester.pumpAndSettle();
    expect(find.text('Parolanız hatalı.'), findsOneWidget);

    await tester.enterText(fields.first, 'dogru-parola');
    await tester.tap(find.text('Değiştir'));
    await tester.pumpAndSettle();
    expect(find.text('Parolan değiştirildi'), findsOneWidget);
    expect(api.password, 'yepyeni-parola');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Etkinliklerde ara'));
    await tester.pumpAndSettle();
    expect(find.text('Giriş Yap'), findsNothing);
  });

  testWidgets('hesap parolayla silinir, bildirimler kalkar', (tester) async {
    final api = FakeApi()..addEvent('Vize', day: 2, reminders: [30]);
    final notifications = FakeNotifications();
    await pumpApp(tester, api, notifications: notifications);
    expect(notifications.scheduled, hasLength(1));
    await openAccount(tester);

    await tester.tap(find.text('Hesabımı sil'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'yanlis');
    await tester.tap(find.text('Kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(find.text('Parolanız hatalı.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'dogru-parola');
    await tester.tap(find.text('Kalıcı olarak sil'));
    await tester.pumpAndSettle();
    expect(find.text('Giriş Yap'), findsOneWidget);
    expect(find.text('Hesabın silindi.'), findsOneWidget);
    expect(notifications.scheduled, isEmpty);
  });

  testWidgets('parolasını unutana yol gösterilir', (tester) async {
    await pumpApp(tester, FakeApi(), signedIn: false);
    await tester.tap(find.text('Parolamı unuttum'));
    await tester.pumpAndSettle();
    expect(find.textContaining('geçici bir parola iste'), findsOneWidget);
  });

  testWidgets('yönetici geçici parola verir', (tester) async {
    final api = FakeApi()
      ..role = 'Admin'
      ..users.first['role'] = 'Admin';
    await pumpApp(tester, api);
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kullanıcılar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Şule Çelik'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Parolayı sıfırla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sıfırla'));
    await tester.pumpAndSettle();
    expect(find.text('Gecici234567'), findsOneWidget);
    expect(api.sent('POST', '/admin/users/2/password-reset'), hasLength(1));
  });
}
