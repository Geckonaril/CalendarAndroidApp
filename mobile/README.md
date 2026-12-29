# Takvim+ mobil uygulaması

Kurulum ve çalıştırma: [docs/KURULUM.md](../docs/KURULUM.md)

## `lib/` klasörü

| Klasör | İçerik |
|---|---|
| `screens/` | Sayfalar; yönetim ekranları `screens/admin/` içinde |
| `views/` | Takvim görünümleri: ay, saat ızgarası, ajanda |
| `widgets/` | Ortak bileşenler ve formlar |
| `state/` | Ekranların dinlediği store ve denetleyiciler |
| `services/` | API istemcisi ve uç noktalar |
| `notifications/` | Hatırlatıcıların Android bildirimleri |
| `models/` | Veri modelleri |
| `theme/`, `utils/`, `data/` | Tema, tarih ve yerleşim yardımcıları, resmî tatiller |

`app.dart` servisleri kurar ve oturumu izler; ekranlar bunlara
`AppScope.of(context)` ile ulaşır.

## Testler

```powershell
flutter analyze
flutter test
```

`test/support/fake_api.dart`, gerçek API'nin yerine geçen bellek içi
sunucudur.
