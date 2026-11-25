import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:takvim_mobile/models/calendar_event.dart';
import 'package:takvim_mobile/screens/auth_screen.dart';
import 'package:takvim_mobile/screens/event_form_screen.dart';

void main() {
  testWidgets('Takvim+ giriş ekranı gösteriliyor', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(onAuthenticated: () {})),
    );

    expect(find.text('Takvim+'), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
    expect(find.text('Hesabın yok mu? Kayıt ol'), findsOneWidget);
  });

  testWidgets('Kayıt ekranına geçiş çalışıyor', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(onAuthenticated: () {})),
    );

    await tester.tap(find.text('Hesabın yok mu? Kayıt ol'));
    await tester.pumpAndSettle();

    expect(find.text('Hesap Oluştur'), findsOneWidget);
    expect(find.text('Ad Soyad'), findsOneWidget);
  });

  testWidgets('Yeni etkinlik formu başlık doğrulaması yapıyor', (tester) async {
    // Formun tamamı ekrana sığsın diye telefon boyutunda bir yüzey.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: EventFormScreen(initialDate: DateTime(2026, 11, 20))),
    );

    expect(find.text('Yeni Etkinlik'), findsOneWidget);
    expect(find.text('20 Kas 2026, Cum'), findsNWidgets(2));
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);

    await tester.tap(find.text('Kaydet'));
    await tester.pump();

    expect(find.text('Başlık gerekli.'), findsOneWidget);
  });

  testWidgets('Düzenleme formu mevcut etkinliği gösteriyor', (tester) async {
    final event = CalendarEvent(
      id: 7,
      title: 'Proje toplantısı',
      location: 'Kütüphane',
      start: DateTime(2026, 11, 20, 14, 30),
      end: DateTime(2026, 11, 20, 15, 45),
    );

    await tester.pumpWidget(MaterialApp(home: EventFormScreen(event: event)));

    expect(find.text('Etkinliği Düzenle'), findsOneWidget);
    expect(find.text('Proje toplantısı'), findsOneWidget);
    expect(find.text('Kütüphane'), findsOneWidget);
    expect(find.text('14:30'), findsOneWidget);
    expect(find.text('15:45'), findsOneWidget);
    expect(find.byTooltip('Sil'), findsOneWidget);
  });

  test('Etkinlik JSON dönüşümü UTC/yerel saat arasında tutarlı', () {
    final event = CalendarEvent.fromJson({
      'id': 1,
      'title': 'Test',
      'startAtUtc': '2026-11-20T10:00:00Z',
      'endAtUtc': '2026-11-20T11:00:00Z',
      'isAllDay': false,
      'calendarId': 3,
      'calendarName': 'Kişisel',
      'calendarColorHex': '#6655D9',
    });

    expect(event.start.isUtc, isFalse);
    expect(event.start.toUtc(), DateTime.utc(2026, 11, 20, 10));

    final json = event.toRequestJson();
    expect(json['startAtUtc'], '2026-11-20T10:00:00.000Z');
    expect(json['calendarId'], 3);
    expect(event.occursOn(event.start), isTrue);
  });
}
