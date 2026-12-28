/// API ile ilgili ortak ayarlar.
///
/// Gerçek Android cihazda `adb reverse tcp:5080 tcp:5080`
/// komutuyla bilgisayardaki API'ye 127.0.0.1 üzerinden erişilir.
///
/// Farklı bir adres gerekirse kod değiştirmeden verilebilir:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080/api`
abstract final class ApiConfig {
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:5080/api',
  );

  static const timeout = Duration(seconds: 15);
}
