
# Takvim Mobil Uygulaması

BLM4587 - Mobil Uygulama Geliştirme Dönem Projesi

## Proje Hakkında

Xiaomi Takvim uygulamasından esinlenen,
Flutter ile geliştirilen Android takvim uygulaması.

Kullanıcılar etkinliklerini gün, hafta, ay, yıl ve ajanda
görünümlerinde takip edebilir; birden çok takvim ve kategoriyle
düzenleyebilir, tekrarlayan etkinlikler oluşturabilir, etkinliklerinde
arama yapabilir ve başlamadan önce bildirim alabilir.

## Kullanılan Teknolojiler

- Flutter / Dart
- ASP.NET Core Web API (.NET 10)
- PostgreSQL
- Entity Framework Core
- Swagger / OpenAPI
- Flutter paketleri: `http`, `table_calendar`, `intl`,
  `flutter_secure_storage`, `shared_preferences`,
  `flutter_local_notifications`

## Klasör Yapısı

- mobile/ : Flutter mobil uygulaması
- api/ : ASP.NET Core Web API
- api.Tests/ : API birim testleri (xUnit)
- scripts/ : API'yi ve telefon bağlantısını başlatan betikler

## API'yi Çalıştırma

Veritabanı bağlantısı ve JWT ayarları `dotnet user-secrets` ile
saklanır (`ConnectionStrings:DefaultConnection`, `Jwt:Key`,
`Jwt:Issuer`, `Jwt:Audience`).

Depo ana dizininde:

    powershell -ExecutionPolicy Bypass -File scripts/start-api.ps1

veya betik kullanmadan:

    dotnet run --project api/Takvim.Api.csproj --urls http://localhost:5080

Geliştirme ortamında bekleyen migration'lar API açılırken
kendiliğinden uygulanır.

- API kontrol adresi: http://localhost:5080/api/health
- Swagger arayüzü: http://localhost:5080/swagger

Yeni migration oluşturmak için:

    dotnet tool restore
    dotnet ef migrations add <Ad> --project api

## Mobil Uygulamayı Çalıştırma

1. Telefonu USB hata ayıklama açıkken bağlayın.
2. `adb reverse tcp:5080 tcp:5080` ile telefonu bilgisayardaki API'ye yönlendirin.
3. mobile klasöründe `flutter pub get` ve `flutter run` komutlarını çalıştırın.

API başka bir adresteyse kod değiştirmeden verilebilir:

    flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080/api

## Testler

    dotnet test api.Tests
    cd mobile
    flutter analyze
    flutter test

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

### Hafta 5 — Takvim Görünümleri ve Takvim Yönetimi

**Web API**

- Takvim ve kategori yönetimi için yeni uç noktalar geliştirildi:

  | Metot | Uç nokta | Açıklama |
  |---|---|---|
  | GET, POST | `/api/calendars` | Takvimleri listeler / yeni takvim oluşturur |
  | GET, PUT, DELETE | `/api/calendars/{id}` | Tek takvimi getirir, günceller, siler |
  | PUT | `/api/calendars/visibility` | Gösterilecek takvimleri belirler |
  | GET, POST | `/api/categories` | Hazır ve kişisel kategorileri listeler / kategori oluşturur |
  | GET, PUT, DELETE | `/api/categories/{id}` | Tek kategoriyi getirir, günceller, siler |

- Her kullanıcının tek bir varsayılan takvimi vardır; bu kural veritabanında koşullu tekil index ile korunur.
- On hazır kategori eklendi; kullanıcılar kendi kategorilerini renk ve simgeyle oluşturabilir.
- Etkinliklere özel renk ve tekrar kuralı eklendi (gün, hafta, ay, yıl; aralık, haftanın günleri, bitiş tarihi).
- Tekrarlayan etkinliklerde değişiklik ve silme "yalnızca bu", "bu ve sonrakiler" veya "tümü" için yapılabilir (`?scope=This|Following|All&occurrenceDate=`).
- `AddCalendarManagement` migration'ı beş tabloluk yapıyı korur ve mevcut verileri yeni alanlara taşır.
- Tüm hatalar aynı biçimde (`{ "message": "..." }`) ve Türkçe döner; açıklamalar Swagger belgesine aktarılır.
- Tekrar hesaplaması için xUnit birim testleri yazıldı.

**Flutter**

- Arayüz ortak bir tasarım sistemiyle yenilendi; açık ve koyu tema, uygulama simgesi ve açılış ekranı eklendi.
- **Hafta, 3 gün ve gün görünümleri:** saat ızgarası, çakışan etkinliklerin yan yana dizilmesi, tüm gün şeridi, "şu an" çizgisi, iki parmakla yakınlaştırma.
- **Ay görünümü:** ızgara yukarı kaydırınca haftaya toplanır, aşağı çekince etkinlik başlıklı tam ekrana açılır.
- **Ajanda ve yıl görünümleri** ile hızlı tarih seçimi için mini takvim (`table_calendar`) eklendi.
- Boş saate dokunarak etkinlik ekleme, basılı tutup sürükleyerek taşıma ve geri alınabilir silme geliştirildi.
- Takvimler yan menüden tek dokunuşla gösterilip gizlenir veya yalnızca biri gösterilir; oluşturma, düzenleme, varsayılan yapma ve silme ekranları eklendi.
- Türkiye'nin resmî tatilleri gösterilir; 2027–2032 dini bayram tarihleri Diyanet İşleri Başkanlığı'nın yayımladığı listelerden alınmıştır.
- Ayarlar: tema, açılış görünümü, haftanın ilk günü, hafta numaraları, resmî tatiller ve varsayılan etkinlik süresi.
- Sahte API ile çalışan arayüz testleri ve yerleşim/tarih birim testleri yazıldı.

### Hafta 6 — Arama, Hatırlatıcılar ve Bildirimler

**Web API**

- Arama ve hatırlatıcı yönetimi için yeni uç noktalar geliştirildi:

  | Metot | Uç nokta | Açıklama |
  |---|---|---|
  | GET | `/api/events/search` | Etkinliklerde arar, filtreler ve sayfalar |
  | GET | `/api/reminders?from=&to=` | Aralıkta gerçekleşecek hatırlatmaları kesin zamanlarıyla listeler |
  | GET, POST | `/api/events/{id}/reminders` | Etkinliğin hatırlatıcılarını listeler / hatırlatıcı ekler |
  | GET, PUT, DELETE | `/api/reminders/{id}` | Tek hatırlatıcıyı getirir, değiştirir (açma/kapatma dahil), siler |

- Arama; metin, takvim, kategori, tarih aralığı, hatırlatıcı ve tekrar ölçütlerini birlikte uygular. Türkçe karakterler ve büyük/küçük harf fark etmez ("ogrenci" araması "Öğrenci" kaydını bulur). Seriler tek kayıt olarak, en yakın tekrarlarıyla döner.
- Hatırlatıcı zamanı sabit bir an yerine "başlangıçtan kaç dakika önce" olarak tutulur; böylece serinin her tekrarında geçerlidir ve etkinlik taşınınca kendiliğinden doğru kalır. `AddRelativeReminders` migration'ı eski kayıtları yeni biçime çevirir.
- Etkinlik kaydedilirken hatırlatıcılar da aynı istekte (`reminders`) gönderilebilir. "Yalnızca bu" veya "bu ve sonrakiler" ile ayrılan etkinlikler serinin hatırlatıcılarını taşır.
- Tarih ve saat doğrulamaları genişletildi: desteklenen yıl aralığı, en uzun etkinlik süresi (bir yıl), ters veya çok uzun sorgu aralıkları, hatırlatma sınırları (en fazla 4 hafta önce, etkinlik başına 5 adet) ve geçersiz parametreler için Türkçe mesajlar.

**Flutter**

- **Etkinliklerim ekranı:** kullanıcının tüm etkinlikleri yaklaşan/geçmiş olarak listelenir; yazdıkça arama, tarih, takvim ve kategori filtreleri, kaydırdıkça yüklenen sayfalar.
- **Bildirim sistemi:** hatırlatıcılar telefonda tam zamanlı alarm olarak kurulur; uygulama kapalıyken, internet yokken ve telefon yeniden başladıktan sonra da gelir. Bildirime dokununca etkinlik açılır, "10 dk ertele" düğmesiyle ertelenir.
- Etkinlikler her değiştiğinde telefondaki bildirimler API ile eşitlenir (önümüzdeki 60 gün, en fazla 200 bildirim); çıkış yapılınca kaldırılır.
- Etkinlik formuna hazır ve özel hatırlatıcılar eklendi; tüm gün etkinliklerinde "1 gün önce 09:00" gibi saatli seçenekler sunulur.
- **Hatırlatıcılar ekranı:** yaklaşan hatırlatmalar listelenir, tek dokunuşla kapatılıp açılır.
- Formda bitişin başlangıçtan önce olması, çok uzun süre ve tekrar aralığını aşan etkinlikler engellenir; aynı saatte başka etkinlik varsa veya tarih geçmişse bilgi verilir.
- Ayarlar: bildirimleri açma/kapatma, varsayılan hatırlatıcılar ve deneme bildirimi.

> Xiaomi, Huawei gibi bazı telefonlar arka plandaki uygulamaları kısıtlar. Bildirim gelmiyorsa telefonun ayarlarında Takvim+ için otomatik başlatma açılmalı ve pil kısıtlaması kaldırılmalıdır.

**Sonraki Hafta:** Yönetici rolüne özel mobil ekranlar, kullanıcı ve içerik yönetimi, rol bazlı yetkilendirme kontrolleri.
