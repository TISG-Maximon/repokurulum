# repokurulum
param(
    [string]$Mod,
    [string]$Deger,
    [string]$Esik
)
$ErrorActionPreference = 'SilentlyContinue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Kok = Join-Path $env:LOCALAPPDATA 'RepoKurulum'
$Dizin = Join-Path $Kok 'gecis'
$AyarDosya = Join-Path $Kok 'gecis-ayar.json'
$HesapKok = Join-Path $env:USERPROFILE '.claude-hesaplar'
$LogYolu = Join-Path $Kok 'logs\hesap-gecis.log'
$Epoch = New-Object DateTime(1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc))
$TestMi = $env:REPOKURULUM_GECIS_TEST -eq '1'

function Write-Gunluk([string]$m) {
    New-Item -ItemType Directory -Force -Path (Split-Path $LogYolu) | Out-Null
    try { [IO.File]::AppendAllText($LogYolu, ('[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $m) + "`r`n", $Utf8) } catch { }
}
function Get-SimdiSn { return [long](([DateTime]::UtcNow - $Epoch).TotalSeconds) }
function Read-Json([string]$Yol) {
    if (-not (Test-Path -LiteralPath $Yol)) { return $null }
    try { return ([IO.File]::ReadAllText($Yol, [Text.Encoding]::UTF8) | ConvertFrom-Json) } catch { return $null }
}
function Save-Json([string]$Yol, $Veri) {
    New-Item -ItemType Directory -Force -Path (Split-Path $Yol) | Out-Null
    [IO.File]::WriteAllText($Yol, ($Veri | ConvertTo-Json -Depth 6), $Utf8)
}
function Read-Ayar {
    $a = Read-Json $AyarDosya
    $s = [pscustomobject]@{ mod = 'sor'; esik = 88 }
    if ($a) {
        if (@('sor', 'otomatik', 'kapali') -contains [string]$a.mod) { $s.mod = [string]$a.mod }
        if ([int]$a.esik -ge 50 -and [int]$a.esik -le 99) { $s.esik = [int]$a.esik }
    }
    return $s
}
function Test-Ad([string]$s) { return ($s -cmatch '^[a-z0-9_-]{1,60}$') }
function Get-GecerliHesap {
    $c = [string]$env:CLAUDE_CONFIG_DIR
    if (-not $c.Trim()) { return 'ana' }
    $t = $c.Trim().TrimEnd('\', '/')
    if ((Split-Path $t -Parent) -eq $HesapKok -and (Test-Ad (Split-Path $t -Leaf))) { return (Split-Path $t -Leaf) }
    return ''
}
function Get-Doluluk([string]$Ad) {
    $ek = ''; if ($Ad -ne 'ana') { $ek = '-' + $Ad }
    $l = Read-Json (Join-Path $Kok ('limit-durum' + $ek + '.json'))
    $s = @{ Yuzde = -1.0; Pencere = ''; Sifir = 0L }
    if (-not $l) { return $s }
    $simdi = Get-SimdiSn
    foreach ($p in @(@('five_hour', '5 saatlik'), @('seven_day', 'haftalik'))) {
        $w = $l.($p[0])
        if (-not $w -or $null -eq $w.used_percentage) { continue }
        $y = [double]$w.used_percentage
        if ([long]$w.resets_at -le $simdi) { $y = 0.0 }
        if ($y -gt $s.Yuzde) { $s.Yuzde = $y; $s.Pencere = $p[1]; $s.Sifir = [long]$w.resets_at }
    }
    return $s
}
function Get-ClaudeSureci {
    if ($TestMi -and $env:REPOKURULUM_GECIS_SUREC -match '^\d+$') { return [int]$env:REPOKURULUM_GECIS_SUREC }
    $tablo = @{}
    foreach ($p in @(Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, Name, CommandLine, CreationDate)) { $tablo[[int]$p.ProcessId] = $p }
    $s = $tablo[[int]$PID]
    $bulunan = 0; $onceki = $false
    for ($i = 0; $s -and $i -lt 24; $i++) {
        $u = $tablo[[int]$s.ParentProcessId]
        if (-not $u -or [int]$u.ProcessId -eq [int]$s.ProcessId) { break }
        if ($u.CreationDate -and $s.CreationDate -and $u.CreationDate -gt $s.CreationDate) { break }
        $claude = [string]$u.Name -match '^(claude|node|bun)(\.exe)?$'
        if ($claude) {
            if (-not $bulunan) {
                if ([string]$u.CommandLine -match '(^|\s)(-p|--print)(\s|$)|--output-format|--input-format|--sdk-url') { return 0 }
                $bulunan = [int]$u.ProcessId
            } elseif (-not $onceki) { return 0 }
        }
        $onceki = $claude
        $s = $u
    }
    return $bulunan
}
function Get-Boy([string]$Yol) { if ($Yol -and (Test-Path -LiteralPath $Yol)) { return (Get-Item -LiteralPath $Yol).Length } return -1L }

function Get-Pencere([string]$Ad, [string]$Alan) {
    $ek = ''; if ($Ad -ne 'ana') { $ek = '-' + $Ad }
    $yol = Join-Path $Kok ('limit-durum' + $ek + '.json')
    $l = Read-Json $yol
    $w = $null; if ($l) { $w = $l.$Alan }
    if (-not $w -or $null -eq $w.used_percentage) { return @{ Kalan = -1; Metin = 'bilinmiyor' } }
    $simdi = Get-SimdiSn
    if ([long]$w.resets_at -le $simdi) { return @{ Kalan = 100; Metin = '%100 (sifirlandi)' } }
    $kalan = [int][Math]::Max(0, 100 - [Math]::Ceiling([double]$w.used_percentage))
    $t = $Epoch.AddSeconds([long]$w.resets_at).ToLocalTime()
    $ne = $t.ToString('HH:mm', [Globalization.CultureInfo]::InvariantCulture)
    if (([long]$w.resets_at - $simdi) -gt 86400) { $ne = $t.ToString('dd.MM HH:mm', [Globalization.CultureInfo]::InvariantCulture) }
    return @{ Kalan = $kalan; Metin = ('%{0} (yenilenme {1})' -f $kalan, $ne) }
}
function Get-Eposta([string]$Ad) {
    $y = Join-Path $env:USERPROFILE '.claude.json'
    if ($Ad -ne 'ana') { $y = Join-Path (Join-Path $HesapKok $Ad) '.claude.json' }
    try { $m = [regex]::Match([IO.File]::ReadAllText($y, [Text.Encoding]::UTF8), '"emailAddress"\s*:\s*"([^"\\\x00-\x1f]{3,120})"'); if ($m.Success) { return $m.Groups[1].Value } } catch { }
    return ''
}
function Get-Hesaplar {
    $adlar = @('ana')
    if (Test-Path -LiteralPath $HesapKok) { $adlar += @(Get-ChildItem -LiteralPath $HesapKok -Directory | ForEach-Object { $_.Name } | Sort-Object) }
    $l = @()
    foreach ($a in $adlar) {
        if (-not (Test-Ad $a)) { continue }
        $k = Join-Path $HesapKok $a
        if ($a -eq 'ana') { $k = Join-Path $env:USERPROFILE '.claude' }
        if (-not (Test-Path -LiteralPath (Join-Path $k '.credentials.json'))) { continue }
        $l += [pscustomobject]@{ Ad = $a; Eposta = (Get-Eposta $a); Bes = (Get-Pencere $a 'five_hour'); Hafta = (Get-Pencere $a 'seven_day'); Doluluk = (Get-Doluluk $a).Yuzde }
    }
    return @($l)
}
function Read-Secim([long]$SonAn) {
    if ($TestMi -and $env:REPOKURULUM_GECIS_SECIM) { $t = $env:REPOKURULUM_GECIS_SECIM; $env:REPOKURULUM_GECIS_SECIM = ''; return $t }
    $bas = [Environment]::TickCount
    while ($true) {
        if ([Console]::KeyAvailable) {
            $t = [Console]::ReadKey($true)
            if ([Math]::Abs([Environment]::TickCount - $bas) -lt 600) { continue }
            if ($t.Key -eq 'Enter') { return 'enter' }
            return ([string]$t.KeyChar).ToLower()
        }
        if ($SonAn -gt 0 -and (Get-SimdiSn) -ge $SonAn) { return 'sure' }
        Start-Sleep -Milliseconds 60
    }
}
function Show-Menu($Istek) {
    $l = @(Get-Hesaplar)
    $eski = [string]$Istek.eski
    $limit = [string]$Istek.neden -eq 'limit'
    Write-Host ''
    if ($limit) { Write-Host ('  Kullanim limiti doldu: ' + $eski) -ForegroundColor Yellow }
    elseif ([string]$Istek.neden -eq 'esik') { Write-Host ('  Limit yaklasti: ' + $eski) -ForegroundColor Yellow }
    Write-Host '  Hangi hesapla devam edilsin?  (ayni konusma, ayni proje, ayni hafiza)' -ForegroundColor Cyan
    Write-Host ''
    Write-Host ('      {0,-16} {1,-30} {2,-26} {3}' -f 'Hesap', 'E-posta', '5 saatlik kalan', 'Haftalik kalan') -ForegroundColor DarkGray
    $n = 0
    foreach ($h in $l) {
        $n++
        $renk = 'Green'; if ($h.Doluluk -ge 88) { $renk = 'Red' } elseif ($h.Doluluk -ge 60) { $renk = 'Yellow' } elseif ($h.Doluluk -lt 0) { $renk = 'Gray' }
        $im = ''; if ($h.Ad -eq $eski) { $im = '  <- su anki' }
        Write-Host ('  [{0}] {1,-16} {2,-30} {3,-26} {4}{5}' -f $n, $h.Ad, $h.Eposta, $h.Bes.Metin, $h.Hafta.Metin, $im) -ForegroundColor $renk
    }
    Write-Host ''
    Write-Host '  Kullanilmayan hesaplarda deger, o hesabin son kullanimindaki kayittir.' -ForegroundColor DarkGray
    $son = 0L
    if ($limit) {
        $son = [long]$Istek.sifir + 90
        if ($son -le (Get-SimdiSn)) { $son = (Get-SimdiSn) + 1800 }
        Write-Host ('  Secim yapmazsan limit yenilenince ({0:HH:mm}) ayni hesapla kendiliginden devam eder. Bu sekmeyi kapatma.' -f $Epoch.AddSeconds($son).ToLocalTime())
        Write-Host '  Numara sec: ' -NoNewline
    } else { Write-Host '  Numara sec  (Enter = ayni hesapta kal): ' -NoNewline }
    while ($true) {
        $c = [string](Read-Secim $son)
        if ($c -eq 'sure') { Write-Host 'limit yenilendi'; return @{ Ad = $eski; Devam = $true } }
        if ($c -eq 'enter' -and -not $limit) { Write-Host $eski; return @{ Ad = $eski; Devam = $false } }
        if ($c -match '^[1-9]$' -and [int]$c -le $l.Count) { $ad = [string]$l[[int]$c - 1].Ad; Write-Host $ad; return @{ Ad = $ad; Devam = $limit } }
    }
}

function Save-Istek($G, [string]$Sekme, [string]$Hesap, [string]$Neden, [long]$Sifir) {
    $efor = [string]$G.effort.level
    $ey = Join-Path $Dizin ('efor-' + $Sekme + '.txt')
    if (-not $efor -and (Test-Path -LiteralPath $ey)) { $efor = [IO.File]::ReadAllText($ey).Trim() }
    if ($efor -notmatch '^(low|medium|high|xhigh|max)$') { $efor = '' }
    Save-Json (Join-Path $Dizin ('istek-' + $Sekme + '.json')) ([pscustomobject][ordered]@{ oturum = [string]$G.session_id; eski = $Hesap; klasor = [string]$G.cwd; transkript = [string]$G.transcript_path; efor = $efor; neden = $Neden; sifir = $Sifir; zaman = (Get-SimdiSn) })
    [IO.File]::WriteAllText((Join-Path $Dizin ('birak-' + [string]$G.session_id + '-' + $Hesap + '.txt')), '1', $Utf8)
}
function Write-Engel([string]$Metin) { [Console]::Out.Write((ConvertTo-Json -Compress ([pscustomobject]@{ decision = 'block'; reason = $Metin }))) }

if ($Mod -eq 'Dur') {
    try {
        $ms = New-Object IO.MemoryStream
        [Console]::OpenStandardInput().CopyTo($ms)
        $g = $Utf8.GetString($ms.ToArray()).TrimStart([char]0xFEFF) | ConvertFrom-Json
    } catch { exit 0 }
    if (-not $g -or $g.agent_id) { exit 0 }
    $olay = [string]$g.hook_event_name
    $elle = $olay -eq 'UserPromptExpansion'
    $sekme = [string]$env:REPOKURULUM_GECIS
    $oturum = [string]$g.session_id
    $hesap = Get-GecerliHesap
    if ($elle -and [string]$g.command_name -ne 'gecis') { exit 0 }
    if ($sekme -notmatch '^\d{4,20}$' -or $env:REPOKURULUM_GLM -eq '1' -or $env:REPOKURULUM_GLM_SEKME -eq '1' -or $oturum -notmatch '^[A-Za-z0-9_-]{8,80}$' -or -not $hesap) {
        if ($elle) { Write-Engel "Bu pencerede hesap gecisi yok. Claude'u ClaudeAc.bat, claude-hesap ya da Son Pencereler ile ac." }
        exit 0
    }
    $ayar = Read-Ayar
    if (-not $elle) {
        New-Item -ItemType Directory -Force -Path $Dizin | Out-Null
        if ($g.effort.level) { [IO.File]::WriteAllText((Join-Path $Dizin ('efor-' + $sekme + '.txt')), [string]$g.effort.level, $Utf8) }
        Get-ChildItem -LiteralPath $Dizin -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-14) } | Remove-Item -Force
        if ($ayar.mod -eq 'kapali') { exit 0 }
        Start-Sleep -Seconds 3
    }
    $durum = Get-Doluluk $hesap
    New-Item -ItemType Directory -Force -Path $Dizin | Out-Null
    if ($elle) {
        if (@(Get-Hesaplar).Count -lt 2) { Write-Engel "Giris yapilmis ikinci hesap yok. Yeni hesap eklemek icin yeni terminalde: claude-hesap <ad>"; exit 0 }
        $surec = Get-ClaudeSureci
        if (-not $surec) { Write-Engel 'Claude sureci bulunamadi; gecis yapilamadi.'; exit 0 }
        Save-Istek $g $sekme $hesap 'elle' $durum.Sifir
        Start-Process -FilePath ((Get-Process -Id $PID).Path) -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Mod Kapat -Deger ' + $surec) -WindowStyle Hidden
        Write-Engel 'Hesap menusu aciliyor...'
        exit 0
    }
    $neden = 'esik'
    if ($olay -eq 'StopFailure') {
        if ([string]$g.error -ne 'rate_limit') { exit 0 }
        $neden = 'limit'
        $metin = [string]$g.error_details + ' ' + [string]$g.last_assistant_message
        if ($durum.Yuzde -lt 90 -and $metin -notmatch "(?i)(session|weekly|5-hour|five-hour|usage) limit") {
            Write-Gunluk "Limit hatasi geldi ama kayitli kullanim %$([int]$durum.Yuzde); gecici sinir olabilir, sorulmadi ($oturum)"
            exit 0
        }
    } else {
        if ($durum.Yuzde -lt $ayar.esik) { exit 0 }
        if (@($g.background_tasks | Where-Object { $_ }).Count -gt 0 -or @($g.session_crons | Where-Object { $_ }).Count -gt 0) { exit 0 }
        $sorulan = Join-Path $Dizin ('soruldu-' + $oturum + '-' + $hesap + '.json')
        $s = Read-Json $sorulan
        if ($s -and [long]$s.sifir -eq $durum.Sifir) { exit 0 }
    }
    if (@(Get-Hesaplar | Where-Object { $_.Ad -ne $hesap -and $_.Doluluk -lt $ayar.esik }).Count -eq 0) { Write-Gunluk "Gecilecek uygun hesap yok ($hesap, $neden)"; exit 0 }
    $surec = Get-ClaudeSureci
    if (-not $surec) { exit 0 }
    $boy = Get-Boy ([string]$g.transcript_path)
    Start-Sleep -Seconds 2
    if ($boy -le 0 -or (Get-Boy ([string]$g.transcript_path)) -ne $boy) { Write-Gunluk "Claude calismaya devam ediyor, is bitince sorulacak ($oturum)"; exit 0 }
    if ($neden -eq 'esik') { Save-Json $sorulan ([pscustomobject]@{ sifir = $durum.Sifir }) }
    Save-Istek $g $sekme $hesap $neden $durum.Sifir
    Write-Gunluk "Gecis menusu aciliyor ($hesap, $neden, %$([int]$durum.Yuzde), $oturum)"
    Stop-Process -Id $surec -Force
    exit 0
}

if ($Mod -eq 'Kapat') {
    if ($Deger -notmatch '^\d+$') { exit 1 }
    Start-Sleep -Seconds 2
    Stop-Process -Id ([int]$Deger) -Force
    exit 0
}

if ($Mod -eq 'Sonra') {
    $sekme = [string]$env:REPOKURULUM_GECIS
    if ($sekme -notmatch '^\d{4,20}$') { exit 0 }
    $istek = Join-Path $Dizin ('istek-' + $sekme + '.json')
    while (Test-Path -LiteralPath $istek) {
        $i = Read-Json $istek
        Remove-Item -LiteralPath $istek -Force
        if (-not $i -or (Get-SimdiSn) - [long]$i.zaman -gt 120 -or [string]$i.oturum -notmatch '^[A-Za-z0-9_-]{8,80}$') { break }
        $E = [char]27
        [Console]::Out.Write("$E[?1000l$E[?1002l$E[?1003l$E[?1006l$E[?1004l$E[?2004l$E[<u$E[?1049l$E[?25h$E[0m$E[2J$E[H")
        try {
            Add-Type -Namespace RepoKurulum -Name Konsol -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);'
            [void][RepoKurulum.Konsol]::SetConsoleMode([RepoKurulum.Konsol]::GetStdHandle(-10), 0x1F7)
        } catch { }
        $secim = $null
        if ([string]$i.neden -ne 'elle' -and (Read-Ayar).mod -eq 'otomatik') {
            $en = @(Get-Hesaplar | Where-Object { $_.Ad -ne [string]$i.eski -and $_.Doluluk -lt (Read-Ayar).esik } | Sort-Object Doluluk)[0]
            if ($en) { $secim = @{ Ad = [string]$en.Ad; Devam = ([string]$i.neden -eq 'limit') } }
        }
        if (-not $secim) { $secim = Show-Menu $i }
        $yeni = [string]$secim.Ad
        $profil = ''
        if ($yeni -ne 'ana') {
            $profil = [string](@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $env:USERPROFILE '.claude\repokurulum-hesap.ps1') -Ad $yeni) | Where-Object { $_ } | Select-Object -Last 1)
            if (-not $profil) { Write-Host '  [HATA] Hesap hazirlanamadi; ana hesapla aciliyor.' -ForegroundColor Red; $yeni = 'ana' }
        }
        if ($profil) { $env:CLAUDE_CONFIG_DIR = $profil } else { Remove-Item Env:\CLAUDE_CONFIG_DIR }
        $env:CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG = '1'
        if (Test-Path -LiteralPath ([string]$i.klasor) -PathType Container) { Set-Location -LiteralPath ([string]$i.klasor) }
        $arg = @()
        if ((Get-Boy ([string]$i.transkript)) -gt 0) { $arg += @('--resume', [string]$i.oturum) } else { $secim.Devam = $false }
        if ([string]$i.efor -match '^(low|medium|high|xhigh|max)$') { $arg += @('--effort', [string]$i.efor) }
        if ($secim.Devam) { $arg += 'Kullanim limiti yuzunden ara verildi; konusma, amac ve proje ayni. Yarim kalan isine KALDIGIN YERDEN devam et; onay sorma. Once dosyalarin ve son adimin durumunu kontrol et, tamamlanmis adimlari tekrarlama. Duran alt ajan ya da arka plan komutu varsa yeniden baslat.' }
        try { $Host.UI.RawUI.WindowTitle = 'Claude - ' + $yeni } catch { }
        Write-Host ''
        if ($yeni -ne [string]$i.eski) { Write-Host ('  Hesap degisti: ' + [string]$i.eski + ' -> ' + $yeni) -ForegroundColor Cyan; Write-Gunluk "Gecis: $($i.eski) -> $yeni ($($i.neden), $($i.oturum))" }
        Write-Host ''
        & claude @arg
    }
    exit 0
}

if ($Mod -eq 'Ayar') {
    $a = Read-Ayar
    if ($Deger) {
        if (@('sor', 'otomatik', 'kapali') -notcontains $Deger) { Write-Host '  Kullanim: claude-hesap gecis sor|otomatik|kapali [esik 50-99]'; exit 1 }
        $a.mod = $Deger
    }
    if ($Esik -match '^\d{2}$' -and [int]$Esik -ge 50) { $a.esik = [int]$Esik }
    Save-Json $AyarDosya $a
    Write-Host ('  Limit dolunca hesap gecisi: ' + $a.mod + ', esik %' + $a.esik)
    if ($a.mod -eq 'otomatik') { Write-Host "  UYARI: Anthropic'in metinleri limitte sormadan hesap degistirmeye acikca izin vermiyor; hesap kisitlanma riski sende. Geri almak: claude-hesap gecis sor" -ForegroundColor Yellow }
    exit 0
}
