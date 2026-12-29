import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:takvim_mobile/utils/dates.dart';

import 'support/fake_api.dart';

/// Her ekran, farklı boyutlarda ve büyük yazıyla taşmadan açılmalı.
/// Taşma olduğunda Flutter hata bildirir ve test başarısız olur.
void main() {
  const sizes = {
    'küçük telefon': Size(320, 568),
    'telefon': Size(360, 740),
    'büyük telefon': Size(411, 914),
    'yatay küçük telefon': Size(568, 320),
    'yatay telefon': Size(914, 411),
    'katlanabilir': Size(673, 841),
    'tablet': Size(800, 1280),
    'yatay tablet': Size(1280, 800),
  };

  // Testlerin varsayılan yazı tipi her harfi kare çizer; gerçek
  // genişlikler için uygulamanın kullandığı Roboto yüklenir.
  setUpAll(() async {
    final fonts = Directory(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts',
    );
    final roboto = FontLoader('Roboto');
    for (final weight in ['regular', 'medium', 'bold']) {
      final bytes = File('${fonts.path}/roboto-$weight.ttf').readAsBytesSync();
      roboto.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await roboto.load();
  });

  FakeApi filledApi() => FakeApi()
    ..role = 'Admin'
    ..users.first['role'] = 'Admin'
    ..users.last['isActive'] = false
    ..addAnnouncement(
      'Uzun başlıklı bir bakım duyurusu',
      message: 'Metin ' * 40,
    )
    ..addEvent(
      'Mobil Uygulama Geliştirme final sınavı ve proje sunumu',
      hour: 10,
      location: 'Teknoloji Fakültesi, A Blok, Amfi 3',
      categoryId: 1,
      reminders: [10, 1440],
    )
    ..addEvent('Çakışan toplantı', hour: 10, minute: 30, calendarId: 2)
    ..addEvent('Kısa', hour: 11, durationMinutes: 15)
    ..addEvent('Gezi', isAllDay: true, spanDays: 3)
    ..addEvent('Yarınki ders', day: 1, reminders: [30]);

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapInMenu(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Takvimler ve ayarlar'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(label),
      120,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    for (final scale in [1.0, 1.3]) {
      group('$name, yazı $scale', () {
        Future<void> open(WidgetTester tester, {bool signedIn = true}) async {
          await pumpApp(
            tester,
            filledApi(),
            signedIn: signedIn,
            size: size,
            textScale: scale,
          );
        }

        testWidgets('giriş ve kayıt', (tester) async {
          await open(tester, signedIn: false);
          final link = find.text('Hesabın yok mu? Kayıt ol');
          await tester.ensureVisible(link);
          await tester.tap(link);
          await tester.pumpAndSettle();
          expect(find.text('Hesap Oluştur'), findsOneWidget);
        });

        testWidgets('takvim görünümleri', (tester) async {
          await open(tester);
          for (final view in ['Hafta', '3 Gün', 'Gün', 'Ajanda', 'Ay']) {
            await openView(tester, view);
            expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
          }
        });

        testWidgets('form ve ayrıntılar', (tester) async {
          await open(tester);
          await tester.tap(find.byTooltip('Yeni etkinlik'));
          await tester.pumpAndSettle(const Duration(milliseconds: 400));
          expect(find.text('Kaydet'), findsOneWidget);
          await back(tester);

          await openView(tester, 'Ajanda');
          await tester.tap(find.textContaining('Mobil Uygulama').first);
          await tester.pumpAndSettle();
          expect(find.text('Düzenle'), findsOneWidget);
        });

        testWidgets('menüdeki ekranlar', (tester) async {
          await open(tester);
          for (final screen in [
            'Deniz Yılmaz', // hesap ekranı
            'Etkinliklerim',
            'Hatırlatıcılar',
            'Takvimleri yönet',
            'Kategoriler',
            'Ayarlar',
          ]) {
            await tapInMenu(tester, screen);
            await back(tester);
          }
        });

        testWidgets('yönetim ekranları', (tester) async {
          await open(tester);
          await tapInMenu(tester, 'Yönetim');
          for (final section in [
            'Kullanıcılar',
            'Hazır kategoriler',
            'Duyurular',
          ]) {
            await tester.ensureVisible(find.text(section));
            await tester.tap(find.text(section));
            await tester.pumpAndSettle();
            await back(tester);
          }

          await tester.ensureVisible(find.text('Kullanıcılar'));
          await tester.tap(find.text('Kullanıcılar'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Şule Çelik'));
          await tester.pumpAndSettle();
          expect(find.text('Kayıt tarihi'), findsOneWidget);
        });

        testWidgets('yıl görünümü', (tester) async {
          await open(tester);
          await tester.tap(find.text(Dates.monthName(DateTime.now())));
          await tester.pumpAndSettle();
          expect(find.text('Ocak'), findsOneWidget);
        });
      });
    }
  }
}
