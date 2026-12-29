# API

Temel adres: `http://localhost:5080/api`. API açıkken etkileşimli belge:
http://localhost:5080/swagger. Hazır örnek istekler:
[`api/Takvim.Api.http`](../api/Takvim.Api.http).

## Kimlik doğrulama

`/auth/register` veya `/auth/login` yanıtındaki `token`, diğer
isteklerde başlık olarak gönderilir:

```http
Authorization: Bearer <token>
```

Token 30 gün geçerlidir ve `/auth/refresh` ile yenilenir. Hesabın durumu
ve rolü her istekte denetlenir; askıya alma, silme ve yetki değişikliği
hemen etkili olur. Parola değişince eski tokenlar geçersizleşir.

Swagger'da: `POST /api/auth/login` ile token alın, **Authorize**
düğmesine yapıştırın.

## Ortak kurallar

- Tarihler ISO 8601 biçiminde ve UTC'dir: `2027-01-05T06:00:00Z`
- Her kullanıcı yalnızca kendi verisine erişir; başkasının kaydı için `404` döner
- Hatalar aynı biçimdedir ve mesaj doğrudan gösterilebilir: `{ "message": "..." }`

| Kod | Anlamı |
|---|---|
| `400` | Geçersiz veri |
| `401` | Oturum yok, süresi dolmuş veya hesap kapatılmış |
| `403` | Yetki yetersiz |
| `404` | Kayıt bulunamadı |
| `409` | Çakışma (aynı ad, varsayılan takvimi silme gibi) |
| `429` | Çok fazla giriş denemesi |
| `503` | Veritabanına ulaşılamıyor |

## Uç noktalar

### Oturum ve hesap

| Metot | Adres | Açıklama |
|---|---|---|
| GET | `/health` | API çalışıyor mu? (giriş gerekmez) |
| POST | `/auth/register` | Hesap ve varsayılan takvim oluşturur (giriş gerekmez) |
| POST | `/auth/login` | Giriş yapar (giriş gerekmez) |
| GET | `/auth/me` | Oturumdaki kullanıcı |
| POST | `/auth/refresh` | Süresi baştan başlayan yeni token |
| GET | `/auth/admin-check` | Yönetici yetkisini sınar |
| PUT | `/account` | Adı değiştirir |
| PUT | `/account/password` | Parolayı değiştirir, diğer oturumları kapatır |
| POST | `/account/delete` | Hesabı tüm verileriyle siler |

### Takvimler ve kategoriler

| Metot | Adres | Açıklama |
|---|---|---|
| GET, POST | `/calendars` | Listeler / oluşturur |
| GET, PUT, DELETE | `/calendars/{id}` | Getirir / günceller / etkinlikleriyle siler |
| PUT | `/calendars/visibility` | Gösterilecek takvimleri belirler |
| GET, POST | `/categories` | Hazır ve kişisel kategoriler / kişisel kategori oluşturur |
| GET, PUT, DELETE | `/categories/{id}` | Getirir / günceller / siler (yalnızca kişisel) |

### Etkinlikler

| Metot | Adres | Açıklama |
|---|---|---|
| GET | `/events?from=&to=` | Aralıktaki etkinlikler (en fazla 366 gün); seriler tekrarlarına ayrılır |
| GET | `/events/search` | Arama ve filtreleme, sayfalı |
| POST | `/events` | Oluşturur |
| GET | `/events/{id}?occurrenceDate=` | Tek etkinlik veya serinin bir tekrarı |
| PUT | `/events/{id}?scope=&occurrenceDate=` | Günceller |
| DELETE | `/events/{id}?scope=&occurrenceDate=` | Siler |

Tekrarlayan etkinliklerde `scope`: `This` (yalnızca bu), `Following` (bu
ve sonrakiler) veya `All` (tümü).

Arama ölçütleri: `q`, `period` (`Upcoming`, `Past`), `calendarId` ve
`categoryId` (yinelenebilir), `from`, `to`, `hasReminder`, `isRecurring`,
`page`, `pageSize`.

Örnek: Pazartesi ve Çarşamba tekrarlanan, 30 dakika önce hatırlatılan ders

```http
POST /api/events
Content-Type: application/json

{
  "title": "Mobil Programlama",
  "location": "Lab 2",
  "startAtUtc": "2027-01-04T06:00:00Z",
  "endAtUtc": "2027-01-04T08:50:00Z",
  "recurrence": { "frequency": "Weekly", "interval": 1, "weekdays": [1, 3] },
  "reminders": [30]
}
```

`frequency`: `Daily`, `Weekly`, `Monthly`, `Yearly`. `weekdays`: 1 = Pazartesi
… 7 = Pazar.

### Hatırlatıcılar

| Metot | Adres | Açıklama |
|---|---|---|
| GET | `/reminders?from=&to=` | Aralıkta gerçekleşecek hatırlatmalar (en fazla 92 gün) |
| GET, PUT, DELETE | `/reminders/{id}` | Getirir / değiştirir, açar, kapatır / siler |
| GET, POST | `/events/{eventId}/reminders` | Etkinliğin hatırlatıcıları / ekler (en fazla 5) |

`minutesBefore`, başlangıçtan kaç dakika önce hatırlatılacağıdır. Tüm gün
etkinliklerinde eksi değer aynı günün içini gösterir (`-540` = 09.00).

### Duyurular ve yönetim

`/admin` adresleri yalnızca `Admin` rolüne açıktır.

| Metot | Adres | Açıklama |
|---|---|---|
| GET | `/announcements` | Gösterilecek duyurular (tüm kullanıcılar) |
| GET | `/admin/stats` | Özet sayılar |
| GET | `/admin/users?q=&role=&isActive=` | Kullanıcı arama, sayfalı |
| GET, DELETE | `/admin/users/{id}` | Kullanıcı bilgisi / hesabı siler |
| PUT | `/admin/users/{id}/role` | Yönetici yapar veya yetkisini alır |
| PUT | `/admin/users/{id}/status` | Askıya alır veya yeniden açar |
| POST | `/admin/users/{id}/password-reset` | Geçici parola verir |
| GET, POST | `/admin/categories` | Hazır kategoriler / ekler |
| GET, PUT, DELETE | `/admin/categories/{id}` | Getirir / günceller / siler |
| GET, POST | `/admin/announcements` | Tüm duyurular / yayınlar |
| GET, PUT, DELETE | `/admin/announcements/{id}` | Getirir / günceller / siler |
