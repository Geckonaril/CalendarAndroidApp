import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/fake_api.dart';

/// Bağlantı kopması, geciken ve bozuk yanıtlar.
void main() {
  Future<void> wait(WidgetTester tester, int seconds) async {
    await tester.pump(Duration(seconds: seconds));
    await tester.pumpAndSettle();
  }

  testWidgets('bağlantı gelince takvim kendiliğinden yenilenir', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(tester, api);

    api.isOffline = true;
    await openView(tester, 'Ajanda');
    await wait(tester, 1);
    expect(find.textContaining('Sunucuya ulaşılamıyor'), findsOneWidget);

    await wait(tester, 6);
    expect(find.textContaining('Sunucuya ulaşılamıyor'), findsOneWidget);

    api
      ..isOffline = false
      ..addEvent('Başka cihazdan');
    await wait(tester, 11);
    expect(find.textContaining('Sunucuya ulaşılamıyor'), findsNothing);
    expect(find.text('Başka cihazdan'), findsOneWidget);
  });

  testWidgets('açılışta API yoksa gelince kendiliğinden açılır', (
    tester,
  ) async {
    final api = FakeApi()..isOffline = true;
    await pumpApp(tester, api);
    expect(find.text('Sunucuya ulaşılamıyor'), findsOneWidget);

    api.isOffline = false;
    await wait(tester, 9);
    expect(find.byTooltip('Yeni etkinlik'), findsOneWidget);
  });

  for (final (name, response, message) in [
    (
      'HTML yanıt',
      http.Response('<html>Merhaba</html>', 200),
      'beklenmeyen bir yanıt',
    ),
    ('yarım JSON', http.Response('[{"id": 1, "ti', 200), 'beklenmeyen bir'),
    ('sunucu hatası', http.Response('', 502), 'Sunucuda bir sorun oluştu'),
    (
      'veritabanı kapalı',
      http.Response.bytes(
        '{"message":"Veritaban\u0131 yok"}'.codeUnits
            .expand((c) => c < 128 ? [c] : [0xC4, 0xB1])
            .toList(),
        503,
      ),
      'Veritabanı yok',
    ),
  ]) {
    testWidgets('$name uygulamayı kilitlemez', (tester) async {
      final api = FakeApi()..brokenResponse = response;
      await pumpApp(tester, api);

      expect(find.textContaining(message), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      api
        ..brokenResponse = null
        ..addEvent('Vize');
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Vize'), findsOneWidget);
    });
  }

  testWidgets('kaydın yanıtı gelmezse kullanıcı uyarılır', (tester) async {
    final api = FakeApi();
    await pumpApp(tester, api);
    await tester.tap(find.byTooltip('Yeni etkinlik'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Vize');

    api.losesWriteResponses = true;
    await tester.tap(find.text('Kaydet'));
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();

    expect(find.textContaining('kaydedilip kaydedilmediğine'), findsOneWidget);
    expect(find.text('Yeni etkinlik'), findsOneWidget);

    // Formdan çıkınca sunucuya ulaşmış olan kayıt takvimde görünür.
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil ve çık'));
    await tester.pumpAndSettle();
    expect(find.text('Vize'), findsOneWidget);
  });
}
