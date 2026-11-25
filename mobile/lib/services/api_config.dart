/// API ile ilgili ortak ayarlar.
///
/// Gerçek Android cihazda `adb reverse tcp:5080 tcp:5080`
/// komutuyla bilgisayardaki API'ye 127.0.0.1 üzerinden erişilir.
class ApiConfig {
  static const baseUrl = 'http://127.0.0.1:5080/api';

  static const timeout = Duration(seconds: 15);
}
