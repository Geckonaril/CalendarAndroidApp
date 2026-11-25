
# Takvim Mobil Uygulaması

BLM4587 - Mobil Uygulama Geliştirme Dönem Projesi

## Proje Hakkında

Xiaomi Takvim uygulamasından esinlenen,
Flutter ile geliştirilen Android takvim uygulaması.

Kullanıcıların etkinlik oluşturmasını, düzenlemesini,
silmesini ve takvim üzerinden görüntülemesini
sağlamak hedeflenmektedir.

## Kullanılan Teknolojiler

- Flutter / Dart
- ASP.NET Core Web API (.NET 10)
- PostgreSQL
- Entity Framework Core

## Klasör Yapısı

- mobile/ : Flutter mobil uygulaması
- api/ : ASP.NET Core Web API

## Mobil Uygulamayı Çalıştırma

1. mobile klasörüne geçin.
2. flutter pub get komutunu çalıştırın.
3. flutter devices ile Android cihazı doğrulayın.
4. flutter run ile uygulamayı başlatın.

## API'yi Çalıştırma

Depo ana dizininde:

dotnet restore api/Takvim.Api.csproj

dotnet run --project api/Takvim.Api.csproj --urls http://localhost:5080 -p:RazorLangVersion=Latest

API kontrol adresi:

GET http://localhost:5080/api/health

## 1. Hafta Çalışmaları

- Flutter ve Android geliştirme ortamı kuruldu.
- Gerçek Android telefonda uygulama çalıştırıldı.
- Hot Reload test edildi.
- Flutter başlangıç ekranı oluşturuldu.
- ASP.NET Core Web API projesi oluşturuldu.
- API health endpoint'i yazıldı ve test edildi.

### Hafta 2 — Veritabanı ve Takvim Arayüzü

- PostgreSQL üzerinde `takvim_flutter` veritabanı oluşturuldu.
- Entity Framework Core ve Npgsql entegrasyonu yapıldı.
- Users, Calendars, Events, Categories ve Reminders tabloları modellendi.
- Tablolar arasındaki bire-çok ilişkiler tanımlandı.
- `InitialCreate` migration oluşturuldu ve veritabanına uygulandı.
- Flutter aylık takvim ekranı geliştirildi.
- Aylar arasında geçiş ve bugüne dönme özellikleri eklendi.
- Gün Detayı ekranı oluşturuldu.
- `Navigator.push` ve `Navigator.pop` ile ekranlar arası gezinme sağlandı.
- Gerçek Android cihaz üzerinde ekran testleri gerçekleştirildi.

### Hafta 3 — Kullanıcı Kimlik Doğrulama ve Yetkilendirme

- ASP.NET Core Web API üzerinde kullanıcı kayıt ve giriş endpoint'leri geliştirildi.
- Kullanıcı parolalarının güvenli şekilde hashlenerek PostgreSQL veritabanında saklanması sağlandı.
- JWT tabanlı kimlik doğrulama sistemi oluşturuldu.
- `User` ve `Admin` rolleri tanımlandı; rol bazlı API erişim kontrolleri uygulandı.
- API üzerinden `401 Unauthorized`, `403 Forbidden` ve `200 OK` yanıtlarıyla yetkilendirme testleri gerçekleştirildi.
- Flutter tarafında Takvim+ tasarımına uygun giriş ve kayıt ekranları geliştirildi.
- Form doğrulamaları eklenerek hatalı e-posta ve parola girişleri kontrol edildi.
- Flutter ile Web API arasında HTTP üzerinden kayıt ve giriş entegrasyonu sağlandı.
- JWT bilgilerinin `flutter_secure_storage` kullanılarak güvenli biçimde saklanması ve oturumun korunması sağlandı.
- Kullanıcı çıkış yapma özelliği eklendi.
- Gerçek Android cihaz üzerinde kayıt, giriş ve rol yetkilendirme işlemleri test edildi.

### Hafta 4 — Etkinlik Yönetimi (CRUD)

- `api/events` altında JWT ile korunan RESTful CRUD uç noktaları geliştirildi:

  | Metot | Uç nokta | Açıklama |
  |---|---|---|
  | GET | `/api/events?from=&to=` | Tarih aralığıyla kesişen etkinlikleri listeler |
  | GET | `/api/events/{id}` | Tek etkinliği getirir |
  | POST | `/api/events` | Yeni etkinlik oluşturur (`201 Created`) |
  | PUT | `/api/events/{id}` | Etkinliği günceller |
  | DELETE | `/api/events/{id}` | Etkinliği siler (`204 No Content`) |

- Her kullanıcı yalnızca kendi takvimlerindeki etkinliklere erişebilir; başka kullanıcıya ait kayıtlar için `404` döner.
- Takvim belirtilmeden oluşturulan etkinlikler kullanıcının varsayılan "Kişisel" takvimine eklenir (takvim yoksa otomatik oluşturulur).
- Başlık, uzunluk ve bitiş zamanının başlangıçtan önce olmaması gibi doğrulamalar eklendi; tarihler PostgreSQL'de UTC olarak saklanır.
- Swagger arayüzü eklendi (`http://localhost:5080/swagger`). "Authorize" düğmesiyle JWT girilerek korumalı uç noktalar test edilebilir. Örnek istekler `api/Takvim.Api.http` dosyasındadır.
- Flutter tarafında `EventService` ile API'ye bağlanan etkinlik oluşturma, listeleme, güncelleme ve silme işlemleri uygulandı.
- Etkinlik formu (başlık, tüm gün, başlangıç/bitiş tarih-saat, konum, açıklama) ve form doğrulamaları eklendi.
- Aylık takvimde etkinlik olan günlerin altında renkli noktalar gösterilir; seçilen gün kartında günün etkinlik özeti yer alır.
- Gün Detayı ekranında günün etkinlikleri listelenir; dokunarak düzenleme, sola kaydırarak silme (onaylı) yapılabilir.
- Tarih ve saat seçicileri Türkçe yerelleştirildi (`flutter_localizations`, `intl`).
- Oturum süresi dolduğunda kullanıcı giriş ekranına yönlendirilir.

**Sonraki Hafta:** Günlük ve haftalık takvim görünümleri, takvim oluşturma ve yönetme, etkinlik kategorileri, renk seçenekleri ve takvimler arasında geçiş.