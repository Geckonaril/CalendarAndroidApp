# Takvim+

BLM4587 Mobil Uygulama Geliştirme I (Flutter) dönem projesi.

Xiaomi Takvim'den esinlenen, Flutter ile geliştirilmiş Android takvim
uygulaması ve onun ASP.NET Core Web API'si. Kullanıcılar etkinliklerini
farklı takvim görünümlerinde yönetir, arar ve başlamadan önce bildirim
alır; yöneticiler kullanıcıları ve ortak içeriği uygulamadan yönetir.
Ders için haftalık geliştirme videoları: https://drive.google.com/drive/folders/19GsBbYIm1gErieT8aFQSJpdvFgiPk8Yr
| Ay | Hafta | Ajanda | Etkinlik formu |
|---|---|---|---|
| ![Ay görünümü](docs/images/ay.png) | ![Hafta görünümü](docs/images/hafta.png) | ![Ajanda](docs/images/ajanda.png) | ![Etkinlik formu](docs/images/form.png) |

| Hatırlatıcılar | Arama | Yönetim | Hesabım |
|---|---|---|---|
| ![Hatırlatıcılar](docs/images/hatirlaticilar.png) | ![Arama](docs/images/arama.png) | ![Yönetim](docs/images/yonetim.png) | ![Hesabım](docs/images/hesap.png) |

![Yatay ekranda ay görünümü](docs/images/yatay.png)

## Özellikler

- **Görünümler:** ay, hafta, 3 gün, gün, ajanda ve yıl; tablet ve yatay ekranda yan yana yerleşim
- **Etkinlikler:** oluşturma, düzenleme, sürükleyerek taşıma, geri alınabilir silme, tekrar kuralları
- **Takvim ve kategoriler:** birden çok takvim, renkler, hazır ve kişisel kategoriler
- **Hatırlatıcılar:** uygulama kapalıyken de gelen, ertelenebilen bildirimler
- **Arama ve filtreleme:** metin, tarih, takvim, kategori, hatırlatıcı ve tekrar ölçütleri
- **Hesap:** kayıt, giriş, ad ve parola değiştirme, hesabı silme
- **Yönetim:** kullanıcılar, hazır kategoriler ve duyurular (yalnızca Admin rolü)
- Türkçe arayüz, açık ve koyu tema, resmî tatiller

## Kurulum

Sıfırdan kurulum, telefonda çalıştırma ve sık karşılaşılan sorunlar:
**[docs/KURULUM.md](docs/KURULUM.md)**

Kurulum bir kez yapıldıktan sonra:

```powershell
# 1. terminal: API (http://localhost:5080)
powershell -ExecutionPolicy Bypass -File scripts/start-api.ps1

# 2. terminal: telefon USB ile bağlıyken uygulama
cd mobile
flutter run --release
```

## Mimari

```mermaid
flowchart LR
    subgraph Telefon
        UI[Flutter ekranları] --> S[Store'lar ve denetleyiciler]
        S --> C[ApiClient]
        S --> N[Android bildirimleri]
    end
    C -- "HTTP, JSON ve JWT" --> A
    subgraph Sunucu
        A[Controller'lar] --> V[Servisler]
        V --> E[Entity Framework Core]
    end
    E --> P[(PostgreSQL)]
```

- **API:** controller'lar yalnızca HTTP ile ilgilenir, iş kuralları servislerdedir. Tekrarlayan seriler tek kayıt olarak saklanır, istenen aralıkta tekrarlarına ayrılır.
- **Mobil:** `CalendarStore` etkinlikleri ay ay önbelleğe alır, ekranlar onu dinler. Bütün istekler `ApiClient` içinden geçer; oturum ve bağlantı hataları tek yerde yönetilir.
- **Güvenlik:** parolalar karma olarak saklanır. Rol ve hesap durumu her istekte veritabanından denetlenir; açıkça izin verilmeyen her uç nokta giriş ister.

Geliştirme ortamında telefon, USB üzerinden bilgisayardaki API'ye
şifresiz HTTP ile bağlanır. İnternete açık bir kurulumda HTTPS
kullanılmalıdır.

### Veritabanı

```mermaid
erDiagram
    Users ||--o{ Calendars : "sahibidir"
    Users |o--o{ Categories : "kişisel kategoriler"
    Calendars ||--o{ Events : "içerir"
    Categories |o--o{ Events : "gruplar"
    Events ||--o{ Reminders : "hatırlatıcıları"
    Events |o--o{ Events : "seriden ayrılan"
    Announcements
```

## Teknolojiler

| Katman | Kullanılanlar |
|---|---|
| Mobil | Flutter, Dart; `http`, `table_calendar`, `intl`, `flutter_secure_storage`, `shared_preferences`, `flutter_local_notifications` |
| API | ASP.NET Core Web API (.NET 10), JWT, Swagger / OpenAPI |
| Veri | PostgreSQL, Entity Framework Core |
| Test | `flutter_test`, xUnit |

## Klasör yapısı

| Klasör | İçerik |
|---|---|
| `mobile/` | Flutter uygulaması ([ayrıntı](mobile/README.md)) |
| `api/` | Web API |
| `api.Tests/` | API birim testleri |
| `scripts/` | API'yi başlatma, telefon bağlantısı ve örnek veri betikleri |
| `docs/` | Belgeler ve ekran görüntüleri |

## Testler

```powershell
dotnet test api.Tests

cd mobile
flutter analyze
flutter test
```

Arayüz testleri gerçek API yerine bellekte çalışan bir sahte sunucu
kullanır; API veya veritabanı gerekmez. Bütün ekranlar sekiz farklı
boyutta, normal ve büyük yazıyla taşmaya karşı denetlenir.

## Belgeler

- [Kurulum](docs/KURULUM.md)
- [API uç noktaları](docs/API.md) (API açıkken Swagger: http://localhost:5080/swagger)
- [Haftalık çalışmalar](docs/HAFTALIK-CALISMALAR.md)

| Hafta | Konu |
|---|---|
| 1 | Geliştirme ortamı, proje iskeletleri |
| 2 | Veritabanı tasarımı, migration, aylık takvim |
| 3 | Kayıt, giriş, JWT ve roller |
| 4 | Etkinlik CRUD uç noktaları ve ekranları |
| 5 | Takvim görünümleri, takvim ve kategori yönetimi |
| 6 | Arama, hatırlatıcılar ve bildirimler |
| 7 | Yönetici ekranları ve erişim güvenliği |
| 8 | Ekran uyumu, hata durumları ve performans |
| 9 | Son testler, belgeler ve final |

## Geliştiren

Serhat Burak Özbakır ([@Geckonaril](https://github.com/Geckonaril))
