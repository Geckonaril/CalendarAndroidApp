# Gösterim için örnek bir hesap ve bu haftaya yayılan etkinlikler oluşturur.
# API açıkken çalıştırılır; parola sorulur ve hiçbir yere yazılmaz.
#
#   powershell -ExecutionPolicy Bypass -File scripts/demo-data.ps1
#
# Hesap zaten varsa ona giriş yapılır; içinde etkinlik varsa dokunulmaz.

param(
    [string]$Email = 'demo@takvim.test',
    [string]$Name = 'Deniz Yılmaz',
    [string]$Api = 'http://localhost:5080',
    [Parameter(Mandatory, HelpMessage = 'Örnek hesabın parolası (en az 10 karakter)')]
    [securestring]$Password
)

[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'

$script:token = $null

# PowerShell 5.1 metni UTF-8 göndermediği için gövde bayta çevrilir.
function Invoke-Api([string]$Method, [string]$Path, $Body) {
    $request = @{
        Method = $Method
        Uri = "$Api/api$Path"
        ContentType = 'application/json; charset=utf-8'
        Headers = @{}
    }
    if ($script:token) { $request.Headers.Authorization = "Bearer $script:token" }
    if ($Body) {
        $json = $Body | ConvertTo-Json -Depth 5
        $request.Body = [Text.Encoding]::UTF8.GetBytes($json)
    }

    # Değişkene alınmazsa liste tek nesne olarak aktarılır.
    $response = Invoke-RestMethod @request
    $response
}

try {
    Invoke-Api GET '/health' | Out-Null
} catch {
    Write-Warning "API'ye ulaşılamadı ($Api). Önce scripts/start-api.ps1 betiğini çalıştırın."
    exit 1
}

$plain = [Net.NetworkCredential]::new('', $Password).Password
$credentials = @{ email = $Email; password = $plain }

try {
    $session = Invoke-Api POST '/auth/register' ($credentials + @{ name = $Name })
    Write-Host "Hesap oluşturuldu: $Email"
} catch {
    try {
        $session = Invoke-Api POST '/auth/login' $credentials
        Write-Host "Var olan hesaba giriş yapıldı: $Email"
    } catch {
        Write-Warning 'Giriş yapılamadı. Parola en az 10 karakter olmalı; hesap varsa kendi parolası girilmeli.'
        exit 1
    }
}
$script:token = $session.token

$found = Invoke-Api GET '/events/search?pageSize=1'
if ($found.upcomingCount + $found.pastCount -gt 0) {
    Write-Host 'Bu hesapta zaten etkinlik var; yeni kayıt eklenmedi.'
    exit 0
}

# ---------------------------------------------------------------

$categories = @{}
foreach ($category in (Invoke-Api GET '/categories')) {
    $categories[$category.name] = $category.id
}

$personal = (Invoke-Api GET '/calendars' | Where-Object isDefault).id
$school = (Invoke-Api POST '/calendars' @{
        name = 'Okul'; colorHex = '#2A8FA8'; description = 'Ders programı ve sınavlar'
    }).id
$work = (Invoke-Api POST '/calendars' @{ name = 'Staj'; colorHex = '#D9713A' }).id

$today = (Get-Date).Date
$monday = $today.AddDays(-(([int]$today.DayOfWeek + 6) % 7))

function Add-Event {
    param(
        [string]$Title, [datetime]$Start, [int]$Minutes = 60, [int]$Calendar = $personal,
        [string]$Category, [string]$Location, [string]$Description,
        [int[]]$Reminders = @(), $Recurrence, [int]$AllDays = 0
    )

    $end = if ($AllDays) { $Start.Date.AddDays($AllDays).AddMinutes(-1) } else { $Start.AddMinutes($Minutes) }

    Invoke-Api POST '/events' @{
        title = $Title
        startAtUtc = $Start.ToUniversalTime().ToString('o')
        endAtUtc = $end.ToUniversalTime().ToString('o')
        isAllDay = [bool]$AllDays
        calendarId = $Calendar
        categoryId = if ($Category) { $categories[$Category] } else { $null }
        location = $Location
        description = $Description
        reminders = $Reminders
        recurrence = $Recurrence
    } | Out-Null
}

function New-Weekly([int[]]$Days) { @{ frequency = 'Weekly'; interval = 1; weekdays = $Days } }

Add-Event 'Mobil Programlama' $monday.AddHours(9) 170 $school 'Eğitim' 'Lab 2' -Reminders 30 -Recurrence (New-Weekly 1, 3)
Add-Event 'Veri Yapıları' $monday.AddDays(1).AddHours(13.5) 110 $school 'Eğitim' 'Amfi 3' -Reminders 15 -Recurrence (New-Weekly 2)
Add-Event 'Ağ Tabanlı Teknolojiler' $monday.AddDays(3).AddHours(10) 120 $school 'Eğitim' 'D-204' -Recurrence (New-Weekly 4)
Add-Event 'Günlük toplantı' $monday.AddHours(8.5) 15 $work 'Toplantı' -Reminders 5 -Recurrence (New-Weekly 1, 2, 3, 4, 5)
Add-Event 'Proje sunumu provası' $today.AddHours(14) 90 $school 'Eğitim' 'Kütüphane, 2. kat' 'Slaytları gözden geçir, demo akışını dene.' -Reminders 10, 60
Add-Event 'Kahve molası' $today.AddHours(14.5) 30 $personal 'Sosyal'
Add-Event 'Spor salonu' $today.AddHours(18.5) 90 $personal 'Spor' -Reminders 30 -Recurrence (New-Weekly ([int]($today.DayOfWeek + 6) % 7 + 1))
Add-Event 'Diş randevusu' $today.AddDays(1).AddHours(11) 45 $personal 'Sağlık' 'Merkez Poliklinik' -Reminders 60, 1440
Add-Event "Elif'in doğum günü" $today.AddDays(2) -Category 'Doğum günü' -Reminders 900 -Recurrence @{ frequency = 'Yearly'; interval = 1 } -AllDays 1
Add-Event 'Ankara gezisi' $today.AddDays(5) -Category 'Seyahat' -AllDays 4
Add-Event 'Kira ödemesi' $today.AddDays(7) -Category 'Ödeme' -Reminders -540 -Recurrence @{ frequency = 'Monthly'; interval = 1 } -AllDays 1
Add-Event 'Final haftası' $today.AddDays(10) -Calendar $school -Category 'Eğitim' -AllDays 5

Write-Host 'Örnek takvim hazır: 3 takvim, 12 etkinlik.'
