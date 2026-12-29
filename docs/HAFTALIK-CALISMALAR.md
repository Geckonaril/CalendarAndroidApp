# Haftalık Çalışmalar

Dönem planındaki dokuz haftada yapılanlar. Güncel kurulum için
[KURULUM.md](KURULUM.md), uç noktaların tamamı için [API.md](API.md).

## Hafta 1 — Ortam ve İskelet Kurulumu

- Flutter ve Android geliştirme ortamı kuruldu.
- Gerçek Android telefonda uygulama çalıştırıldı.
- Hot Reload test edildi.
- Flutter başlangıç ekranı oluşturuldu.
- ASP.NET Core Web API projesi oluşturuldu.
- API health endpoint'i yazıldı ve test edildi.

## Hafta 2 — Veritabanı ve Takvim Arayüzü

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

## Hafta 3 — Kullanıcı Kimlik Doğrulama ve Yetkilendirme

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

## Hafta 4 — Etkinlik Yönetimi (CRUD)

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

## Hafta 5 — Takvim Görünümleri ve Takvim Yönetimi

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

## Hafta 6 — Arama, Hatırlatıcılar ve Bildirimler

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

## Hafta 7 — Yönetici Ekranları ve Erişim Güvenliği

**Web API**

- Yalnızca `Admin` rolünün erişebildiği uç noktalar geliştirildi; diğer kullanıcılar `403`, giriş yapmayanlar `401` alır:

  | Metot | Uç nokta | Açıklama |
  |---|---|---|
  | GET | `/api/admin/stats` | Kullanıcı ve içerik sayılarının özeti |
  | GET | `/api/admin/users?q=&role=&isActive=` | Kullanıcıları arar, filtreler ve sayfalar |
  | GET, DELETE | `/api/admin/users/{id}` | Kullanıcı bilgisi / hesabı verileriyle siler |
  | PUT | `/api/admin/users/{id}/role` | Yönetici yapar veya yetkisini alır |
  | PUT | `/api/admin/users/{id}/status` | Hesabı askıya alır veya yeniden açar |
  | GET, POST, PUT, DELETE | `/api/admin/categories` | Herkese açık hazır kategorileri yönetir |
  | GET, POST, PUT, DELETE | `/api/admin/announcements` | Duyuruları yönetir |
  | GET | `/api/announcements` | Kullanıcıya gösterilecek duyurular |

- **Güncel yetki denetimi:** JWT iki saat geçerli olduğu için rol ve hesap durumu her istekte veritabanından okunur. Yetkisi alınan, askıya alınan veya silinen kullanıcının erişimi hemen kesilir.
- **Varsayılan olarak kapalı erişim:** özellikle açık bırakılmayan her uç nokta giriş ister. Birim testleri, yeni eklenen bir yönetici adresinde rol denetiminin unutulmasını yakalar.
- Yönetici kendi yetkisini alamaz, hesabını askıya alamaz veya silemez; işlemler sıraya alındığı için sistem yöneticisiz kalmaz.
- Giriş ve kayıt istekleri IP adresi başına dakikada 10 ile sınırlandı (`Auth:AttemptsPerMinute`); aşılınca `429` döner.
- Kişisel gizlilik için yöneticiler etkinliklerin içeriğini değil, yalnızca sayılarını görür.
- `AddUserManagement` migration'ı hesap durumunu, son giriş zamanını ve `Announcements` tablosunu ekler.

**Flutter**

- Yan menüde yalnızca yöneticilere görünen **Yönetim** bölümü: özet sayılar ve yönetim ekranları.
- **Kullanıcılar:** arama, rol ve durum filtresi; ayrıntı ekranından yönetici yapma, askıya alma ve silme. Etkisi büyük işlemler onay ister.
- **Hazır kategoriler:** ekleme, düzenleme ve silme; değişiklik tüm kullanıcılara yansır.
- **Duyurular:** başlık, metin ve isteğe bağlı bitiş günüyle yayınlanır; kullanıcıların takviminin üstünde görünür ve kapatılabilir.
- Oturum kesildiğinde nedeni (süre dolması, askıya alma, silinme) gösterilir; yetkisi alınan yöneticinin açık yönetim ekranları kapanır.
- Oturum hatalarının yönetimi `ApiClient` içinde, sayfalı listelerin davranışı `PagedSearch` içinde toplandı.

## Hafta 8 — Ekran Uyumu, Hata Durumları ve Performans

**Ekran boyutları**

- Geniş ve yatay ekranlarda (tablet, katlanabilir, döndürülmüş telefon) alt çubuğun yerini yan çubuk alır; takvim alanı kapanmaz.
- Geniş ekranda ay görünümü ile seçili günün etkinlikleri yan yana gösterilir; yer varsa ızgarada etkinlik başlıkları da yazılır.
- Form ve listeler geniş ekranda okunur genişlikte ortalanır.
- Tüm ekranlar 8 boyutta, normal ve büyük yazıyla otomatik testle açılır; taşma olursa test başarısız olur.

**Bağlantı ve hata durumları**

- Bağlantı kopunca uygulama artan aralıklarla kendiliğinden yeniden dener; geri gelince takvim yenilenir. Açılışta API yoksa da aynı şekilde beklenir.
- Bozuk veya yarım yanıtlar uygulamayı kilitlemez, açıklama gösterilir.
- Kaydetme yanıtı gecikirse kullanıcı, aynı kaydı iki kez oluşturmaması için uyarılır ve takvim sunucudaki gerçek durumla yenilenir.
- Veritabanına ulaşılamadığında API `503` ve açıklayıcı mesaj döner.

**Performans** (10.000 etkinlik ve 300 seri içeren test kullanıcısıyla)

  | Ölçüm | Önce | Sonra |
  |---|---|---|
  | 3 aylık etkinlik listesinin aktarım boyutu | 13,0 MB | 0,5 MB |
  | Hatırlatma listesinin aktarım boyutu | 3,8 MB | 0,2 MB |
  | Uygulamada bir yılın günlerini hazırlama (6.000 etkinlik) | 2,2 sn | 0,2 sn |

- API yanıtları sıkıştırılır; arama, bu veri miktarında yaklaşık 0,1 saniyede tamamlanır.
- Uygulama etkinlikleri güne göre dizinler; her gün için ayın tamamı taranmaz.
- Mobil ölçümler bilgisayarda, geliştirme derlemesiyle yapılmıştır; telefondaki süreler farklı olabilir.

## Hafta 9 — Son Testler, Belgeler ve Final

**Tamamlanan eksikler**

- **Hesabım ekranı:** kullanıcı adını ve parolasını değiştirebilir, hesabını parolasıyla onaylayarak silebilir.
- **Kalıcı oturum:** oturum iki saat yerine 30 gün geçerlidir ve uygulama kullanıldıkça yenilenir. Parola değişince diğer cihazlardaki oturumlar kapanır.
- **Unutulan parola:** yönetici, yalnızca bir kez gösterilen geçici bir parola verebilir.
- `AddTokenVersion` migration'ı, parola değişikliğinden önce verilmiş oturumları geçersiz kılmak için kullanılan sürüm alanını ekler.

**Son testler**

- Mobil uygulamada 218, API'de 37 otomatik test; ayrı bir test veritabanında API için 304 uçtan uca kontrol.
- Android emülatöründe yayın derlemesiyle ana akışların baştan sona denenmesi.
- Kurulum belgesinin, deponun temiz bir kopyasında baştan uygulanarak doğrulanması.

**Belgeler ve depo**

- Kurulum ve API belgeleri `docs/` klasöründe toplandı, README sadeleştirildi.
- Gösterim için örnek takvim oluşturan `scripts/demo-data.ps1` eklendi.
- Flutter ve Gradle şablonlarından kalan açıklamalar temizlendi.
