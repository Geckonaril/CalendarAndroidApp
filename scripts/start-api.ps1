# Takvim+ Web API'sini http://localhost:5080 adresinde başlatır.
# Windows Uygulama Denetimi Takvim.Api.exe'yi engellediği için
# API derlendikten sonra DLL üzerinden çalıştırılır.

[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'

$apiDir = Join-Path $PSScriptRoot '..\api' | Resolve-Path
$port = 5080

# Port boş mu? WSL "mirrored" ağ modunda WSL içindeki süreçler
# netstat'ta görünmeden portu tutabildiği için doğrudan bağlanmayı deneriz.
try {
    $probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $port)
    $probe.Start()
    $probe.Stop()
} catch {
    Write-Warning "Port $port zaten kullanımda; API büyük ihtimalle başka bir yerde çalışıyor."
    Write-Host "Kontrol: http://localhost:$port/api/health"
    Write-Host "WSL içinde eski bir API açık kaldıysa kapatmak için:"
    Write-Host "  wsl -d Ubuntu -- pkill -f Takvim.Api"
    exit 0
}

# Gerekli ayarlar user-secrets içinde var mı?
$secrets = & dotnet user-secrets list --project $apiDir 2>$null
foreach ($key in 'ConnectionStrings:DefaultConnection', 'Jwt:Key', 'Jwt:Issuer', 'Jwt:Audience') {
    if (-not ($secrets -match [regex]::Escape($key))) {
        Write-Warning "user-secrets içinde '$key' tanımlı değil. Rehberdeki 'API ayarları' adımına bakın."
    }
}

# Telefon bağlıysa yönlendirmeyi de yap.
& (Join-Path $PSScriptRoot 'adb-reverse.ps1')

Write-Host "API derleniyor..."
& dotnet build $apiDir -nologo -v quiet -p:RazorLangVersion=Latest
if ($LASTEXITCODE -ne 0) {
    Write-Error "Derleme başarısız."
    exit 1
}

Set-Location $apiDir
$env:ASPNETCORE_ENVIRONMENT = 'Development'

Write-Host ""
Write-Host "API başlatılıyor:  http://localhost:$port"
Write-Host "Swagger:           http://localhost:$port/swagger"
Write-Host "Durdurmak için Android Studio'daki kırmızı Stop düğmesine basın."
Write-Host ""

& dotnet 'bin\Debug\net10.0\Takvim.Api.dll' --urls "http://localhost:$port"
