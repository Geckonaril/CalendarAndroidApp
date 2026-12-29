# Telefondaki 127.0.0.1:5080 adresini bilgisayardaki API'ye yönlendirir.
# start-api.ps1 telefon bağlıysa bunu kendisi çalıştırır; kablo
# çıkarılıp takılınca elle yeniden çalıştırılmalıdır.

[Console]::OutputEncoding = [Text.Encoding]::UTF8

$adb = (Get-Command adb -ErrorAction SilentlyContinue).Source
if (-not $adb) {
    $adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
}

if (-not (Test-Path $adb)) {
    Write-Warning "adb bulunamadı. Android SDK platform-tools kurulu mu?"
    exit 0
}

$devices = & $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\sdevice$' }

if (-not $devices) {
    Write-Warning "Bağlı telefon bulunamadı (USB hata ayıklama açık mı?). adb reverse atlandı."
    exit 0
}

& $adb reverse tcp:5080 tcp:5080 | Out-Null

if ($LASTEXITCODE -eq 0) {
    Write-Host "adb reverse tamam: telefon 127.0.0.1:5080 -> bilgisayar localhost:5080"
} else {
    Write-Warning "adb reverse başarısız oldu (birden fazla cihaz bağlıysa yalnızca telefonu bırakın)."
}

exit 0
