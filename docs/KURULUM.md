# Kurulum

Windows'ta sıfırdan kurulum. Komutlar PowerShell içindir ve aksi
belirtilmedikçe deponun ana klasöründe çalıştırılır.

## 1. Gereken programlar

| Program | Sürüm | Not |
|---|---|---|
| [.NET SDK](https://dotnet.microsoft.com/download) | 10 | API |
| [PostgreSQL](https://www.postgresql.org/download/windows/) | 15 veya üstü | Projede 18 kullanıldı; kurulumda belirlenen `postgres` parolası gerekir |
| [Flutter](https://docs.flutter.dev/get-started/install/windows) | 3.47 veya üstü | Mobil uygulama |
| [Android Studio](https://developer.android.com/studio) | Güncel | SDK Manager'dan Android SDK Platform 37 ve NDK kurulmalıdır |

Kurulumları kontrol edin:

```powershell
dotnet --version
flutter doctor
```

## 2. Depoyu indirme

```powershell
git clone https://github.com/Geckonaril/CalendarAndroidApp.git
cd CalendarAndroidApp
```

## 3. API ayarları

Parola ve anahtarlar depoda tutulmaz; `dotnet user-secrets` ile
bilgisayarınızda saklanır.

Veritabanı bağlantısı (`PAROLA` yerine PostgreSQL parolanızı yazın):

```powershell
dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Host=localhost;Port=5432;Database=takvim_flutter;Username=postgres;Password=PAROLA" --project api
```

JWT ayarları (anahtar rastgele üretilir):

```powershell
$bytes = New-Object byte[] 48; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
dotnet user-secrets set "Jwt:Key" ([Convert]::ToBase64String($bytes)) --project api
dotnet user-secrets set "Jwt:Issuer" "TakvimApi" --project api
dotnet user-secrets set "Jwt:Audience" "TakvimMobile" --project api
```

İsteğe bağlı ayarlar:

| Ayar | Varsayılan | Açıklama |
|---|---|---|
| `Admin:Email` | yok | Kayıtlı olan bu hesap API açılırken yönetici yapılır |
| `Jwt:LifetimeDays` | 30 | Oturumun geçerlilik süresi (gün) |
| `Auth:AttemptsPerMinute` | 10 | IP adresi başına dakikadaki giriş ve kayıt denemesi |
| `Calendar:TimeZone` | `Europe/Istanbul` | Tekrarların hesaplandığı saat dilimi |

## 4. API'yi çalıştırma

```powershell
powershell -ExecutionPolicy Bypass -File scripts/start-api.ps1
```

Veritabanı yoksa oluşturulur, tablolar ve hazır kategoriler ilk açılışta
kendiliğinden eklenir. Kontrol için:

- http://localhost:5080/api/health
- http://localhost:5080/swagger

Betik kullanmadan: `dotnet run --project api --urls http://localhost:5080`

## 5. Uygulamayı telefonda çalıştırma

1. Telefonda **Geliştirici seçenekleri → USB hata ayıklama**'yı açın. Xiaomi telefonlarda **USB üzerinden yükle** de açılmalıdır.
2. Telefonu USB ile bağlayın, ekrandaki izni onaylayın.
3. Telefonu bilgisayardaki API'ye yönlendirin (API betiği bunu telefon bağlıysa kendisi yapar):

   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/adb-reverse.ps1
   ```

4. Uygulamayı kurun ve açın:

   ```powershell
   cd mobile
   flutter pub get
   flutter run --release
   ```

**Emülatörde** bilgisayarın adresi farklıdır:

```powershell
cd mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080/api
```

## 6. İlk yönetici

Hesabı uygulamadan oluşturun, e-postasını yazın ve API'yi yeniden başlatın:

```powershell
dotnet user-secrets set "Admin:Email" "ornek@takvim.com" --project api
```

Sonraki yöneticiler uygulamadaki **Yönetim → Kullanıcılar** ekranından atanır.

## 7. Örnek veri (isteğe bağlı)

API açıkken, gösterim için dolu bir takvim oluşturur. Parola sorulur ve
kaydedilmez:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/demo-data.ps1
```

Hesap: `demo@takvim.test`

## Sık karşılaşılan sorunlar

| Belirti | Çözüm |
|---|---|
| "Veritabanına bağlanılamadı" | PostgreSQL hizmetinin çalıştığını (`Get-Service postgresql*`) ve bağlantı bilgisindeki parolayı kontrol edin |
| "user-secrets içinde … tanımlı değil" | 3. adımdaki ayarı girin |
| Uygulama "Sunucuya ulaşılamıyor" diyor | API'nin açık olduğunu kontrol edin, `scripts/adb-reverse.ps1` betiğini yeniden çalıştırın. Kablo çıkarılınca yönlendirme silinir |
| "Port 5080 zaten kullanımda" | API başka bir terminalde açıktır; orada `Ctrl + C` ile durdurun |
| `dotnet run` "Uygulama Denetimi" nedeniyle engelleniyor | `scripts/start-api.ps1` betiğini kullanın; API'yi imzasız `.exe` yerine `dotnet` ile başlatır |
| "Çok fazla deneme yapıldı" | Bir dakika bekleyin |
| Bildirimler gelmiyor | Uygulamada **Ayarlar → Deneme bildirimi gönder**'i deneyin. Xiaomi ve Huawei'de otomatik başlatmayı açın, pil kısıtlamasını kaldırın |
| Derlemede NDK veya SDK hatası | Android Studio → SDK Manager'dan eksik bileşeni kurun, `flutter doctor` ile kontrol edin |

## Geliştirme

Model değişikliğinden sonra migration oluşturma:

```powershell
dotnet tool restore
dotnet ef migrations add Ad --project api
```

Bekleyen migration'lar geliştirme ortamında API açılırken uygulanır.

APK dosyası oluşturma:

```powershell
cd mobile
flutter build apk --release
```

Dosya: `mobile/build/app/outputs/flutter-apk/app-release.apk`. Yayın
derlemesi hata ayıklama anahtarıyla imzalanır; mağazaya yüklemek için
ayrı bir imza anahtarı gerekir. APK, API'ye telefonun `127.0.0.1:5080`
adresinden ulaşır; bu yüzden USB yönlendirmesi yine gereklidir.
