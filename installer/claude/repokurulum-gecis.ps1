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
    $s = [pscustomobject]@{ mod = 'sor'; esik = 0; surum = 2 }
    if ($a) {
        if (@('sor', 'otomatik', 'kapali') -contains [string]$a.mod) { $s.mod = [string]$a.mod }
        if ([int]$a.esik -ge 50 -and [int]$a.esik -le 99 -and ([int]$a.esik -ne 88 -or [int]$a.surum -ge 2)) { $s.esik = [int]$a.esik }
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
function Get-Baglam([string]$Oturum) {
    $b = Read-Json (Join-Path $Dizin ('baglam-' + $Oturum + '.json'))
    $s = @{ Token = 0L; Pencere = 0L }
    if ($b) { $s.Token = [long]$b.token; $s.Pencere = [long]$b.pencere }
    return $s
}
function Get-Esik($Ayar, $Baglam) {
    if ($Ayar.esik -gt 0) { return [int]$Ayar.esik }
    if ($Baglam.Token -gt 400000) { return 85 }
    return 90
}
function Get-Asanlar([string]$Ad, [int]$Sinir) {
    $ek = ''; if ($Ad -ne 'ana') { $ek = '-' + $Ad }
    $l = Read-Json (Join-Path $Kok ('limit-durum' + $ek + '.json'))
    $s = @{}
    if (-not $l) { return $s }
    foreach ($p in 'five_hour', 'seven_day') {
        $w = $l.$p
        if ($w -and $null -ne $w.used_percentage -and [long]$w.resets_at -gt (Get-SimdiSn) -and [double]$w.used_percentage -ge $Sinir) { $s[$p] = [long]$w.resets_at }
    }
    return $s
}
function Test-Kayitli($Kayit, $Asan) {
    if (-not $Kayit) { return $false }
    foreach ($p in $Asan.Keys) { if ([long]$Kayit.$p -lt ([long]$Asan[$p] - 1800)) { return $false } }
    return $true
}
function Save-Kayit([string]$Yol, $Asan, $Ek) {
    $k = [ordered]@{}
    $e = Read-Json $Yol
    foreach ($p in 'five_hour', 'seven_day') { $k[$p] = 0L; if ($e) { $k[$p] = [long]$e.$p }; if ($Asan.ContainsKey($p)) { $k[$p] = [long]$Asan[$p] } }
    if ($Ek) { foreach ($a in $Ek.Keys) { $k[$a] = $Ek[$a] } }
    Save-Json $Yol ([pscustomobject]$k)
}
function Test-Bosta([string]$Yol) {
    if (-not $Yol -or -not (Test-Path -LiteralPath $Yol)) { return $false }
    $fs = $null
    try {
        $fs = New-Object IO.FileStream($Yol, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite, Delete'))
        $n = [int][Math]::Min([long]$fs.Length, [long]2MB)
        [void]$fs.Seek(-$n, [IO.SeekOrigin]::End)
        $b = New-Object byte[] $n; $o = 0
        while ($o -lt $n) { $x = $fs.Read($b, $o, $n - $o); if ($x -le 0) { break }; $o += $x }
        $satirlar = $Utf8.GetString($b, 0, $o) -split "`n"
    } catch { return $false } finally { if ($fs) { $fs.Dispose() } }
    for ($i = $satirlar.Count - 1; $i -ge 0; $i--) {
        $t = $satirlar[$i]
        if ($t -notmatch '"type"\s*:\s*"(user|assistant)"' -or $t -match '"isSidechain"\s*:\s*true') { continue }
        try { $j = $t | ConvertFrom-Json } catch { continue }
        if (@('user', 'assistant') -notcontains [string]$j.type) { continue }
        if ([string]$j.type -eq 'user') { return $false }
        return (@($j.message.content | Where-Object { [string]$_.type -eq 'tool_use' }).Count -eq 0)
    }
    return $false
}
function Get-YarimIsler([string]$Transkript, $Gorevler) {
    $l = @()
    $d = Join-Path ($Transkript -replace '\.jsonl$', '') 'subagents'
    $wd = Join-Path $d 'workflows'
    if (Test-Path -LiteralPath $wd) {
        foreach ($k in @(Get-ChildItem -LiteralPath $wd -Directory -Filter 'wf_*' | Sort-Object LastWriteTime -Descending | Select-Object -First 12)) {
            $j = Join-Path $k.FullName 'journal.jsonl'
            if (-not (Test-Path -LiteralPath $j)) { continue }
            $m = ''; try { $fs = New-Object IO.FileStream($j, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite, Delete')); $sr = New-Object IO.StreamReader($fs, $Utf8); $m = $sr.ReadToEnd(); $sr.Dispose() } catch { }
            $bas = [regex]::Matches($m, '(?m)^\{"type":"started"').Count; $bit = [regex]::Matches($m, '(?m)^\{"type":"result"').Count
            if ($bas -le $bit) { continue }
            $b = @(Get-ChildItem -LiteralPath (Join-Path ($Transkript -replace '\.jsonl$', '') 'workflows\scripts') -Filter ('*' + $k.Name + '.js') | Select-Object -First 1)
            $yol = ''; if ($b.Count) { $yol = $b[0].FullName }
            $l += ('workflow runId=' + $k.Name + ' biten ajan=' + $bit + '/' + $bas + ' betik=' + $yol)
        }
    }
    foreach ($g in @($Gorevler | Where-Object { $_ })) { $l += ([string]$g.type + ' id=' + [string]$g.id + ' ' + ([string]$g.description -replace '[\r\n"]', ' ') + ' (' + [string]$g.status + ')') }
    return @($l | Select-Object -First 20)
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
    if (Test-Path -LiteralPath $HesapKok) {
        foreach ($e in @(Get-ChildItem -LiteralPath $HesapKok -Directory | ForEach-Object { $_.Name } | Sort-Object)) {
            if ((Test-Ad $e) -and @($l | ForEach-Object { $_.Ad }) -notcontains $e) { Write-Host ('   -  {0,-16} giris yapilmamis (Repo Kurulum > Claude Hesabi Bagla)' -f $e) -ForegroundColor DarkGray }
        }
    }
    if (@($Istek.arka).Count) { Write-Host ('  Arka planda suren is: ' + (@($Istek.arka) -join '; ')) -ForegroundColor Yellow }
    Write-Host ''
    Write-Host '  Kullanilmayan hesaplarda deger, o hesabin son kullanimindaki kayittir.' -ForegroundColor DarkGray
    $tk = [long]$Istek.token
    if ($tk -gt 0) {
        $pn = ''; if ([long]$Istek.pencere -gt 0) { $pn = ', ozetleme siniri yaklasik ' + [int]([long]$Istek.pencere / 1000) + ' bin' }
        Write-Host ('  Konusma boyutu: ' + [int]($tk / 1000) + ' bin token' + $pn + '. Yeni hesap ilk mesajda bunu bastan okur.') -ForegroundColor DarkGray
        if ($tk -gt 400000) { Write-Host '  UYARI: Buyuk baglam (1M). Ilk mesaj secilen hesabin kotasindan cok yer; hakki en cok kalan hesabi sec.' -ForegroundColor Yellow }
    }
    if ([string]$Istek.devir) { Write-Host '  Devir notu yazildi: yeni hesap once ozet verip onayini bekleyecek.' -ForegroundColor DarkGray }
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

function Get-Arka([string]$Oturum) {
    $a = Read-Json (Join-Path $Dizin ('arka-' + $Oturum + '.json'))
    if (-not $a) { return @() }
    return @($a.isler | Where-Object { $_ } | Select-Object -First 8 | ForEach-Object { ([string]$_.tur + ' ' + [string]$_.ad).Trim() })
}
function Save-Istek($G, [string]$Sekme, [string]$Hesap, [string]$Neden, [long]$Sifir, [string]$Secilen = '') {
    $efor = ''
    if (-not $G.agent_id) { $efor = [string]$G.effort.level }
    $ey = Join-Path $Dizin ('efor-' + $Sekme + '.txt')
    if (-not $efor -and (Test-Path -LiteralPath $ey)) { $efor = [IO.File]::ReadAllText($ey).Trim() }
    if ($efor -notmatch '^(low|medium|high|xhigh|max)$') { $efor = '' }
    $o = [string]$G.session_id
    $bg = Get-Baglam $o
    $devir = Join-Path $Dizin ('devir-' + $o + '.md')
    if (-not (Test-Path -LiteralPath $devir) -or (Get-Item -LiteralPath $devir).LastWriteTime -lt (Get-Date).AddHours(-12)) { $devir = '' }
    Save-Json (Join-Path $Dizin ('istek-' + $Sekme + '.json')) ([pscustomobject][ordered]@{ oturum = $o; eski = $Hesap; klasor = [string]$G.cwd; transkript = [string]$G.transcript_path; efor = $efor; neden = $Neden; sifir = $Sifir; token = $bg.Token; pencere = $bg.Pencere; devir = $devir; yarim = @(Get-YarimIsler ([string]$G.transcript_path) $null).Count; uzak = (Test-Uzak); arka = @(Get-Arka $o); secilen = $Secilen; zaman = (Get-SimdiSn) })
    [IO.File]::WriteAllText((Join-Path $Dizin ('birak-' + $o + '-' + $Hesap + '.txt')), '1', $Utf8)
}
function Write-Engel([string]$Metin) { [Console]::Out.Write((ConvertTo-Json -Compress ([pscustomobject]@{ decision = 'block'; reason = $Metin }))) }
function Read-Girdi {
    try {
        $ms = New-Object IO.MemoryStream
        [Console]::OpenStandardInput().CopyTo($ms)
        return ($Utf8.GetString($ms.ToArray()).TrimStart([char]0xFEFF) | ConvertFrom-Json)
    } catch { return $null }
}
function Test-Ortam([string]$Sekme, [string]$Oturum, [string]$Hesap) {
    return ($Sekme -match '^\d{4,20}$' -and $env:REPOKURULUM_GLM -ne '1' -and $env:REPOKURULUM_GLM_SEKME -ne '1' -and $Oturum -match '^[A-Za-z0-9_-]{8,80}$' -and $Hesap)
}
function Set-LimitDolu([string]$Ad, [string]$Metin) {
    $alan = 'five_hour'; if ($Metin -match '(?i)weekly') { $alan = 'seven_day' }
    $sifir = (Get-SimdiSn) + 1800
    $m = [regex]::Match($Metin, '(?i)resets?\s+(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\s*(?:\(([^)]+)\))?')
    if ($m.Success) {
        $sa = [int]$m.Groups[1].Value % 12; if ($m.Groups[3].Value -match '(?i)pm') { $sa += 12 }
        $dk = 0; if ($m.Groups[2].Success) { $dk = [int]$m.Groups[2].Value }
        if ($m.Groups[4].Value -match '(?i)UTC|GMT') { $t = [DateTime]::UtcNow.Date.AddHours($sa).AddMinutes($dk) } else { $t = (Get-Date).Date.AddHours($sa).AddMinutes($dk).ToUniversalTime() }
        if ($t -le [DateTime]::UtcNow) { $t = $t.AddDays(1) }
        $sifir = [long](($t - $Epoch).TotalSeconds)
    }
    $ek = ''; if ($Ad -ne 'ana') { $ek = '-' + $Ad }
    $yol = Join-Path $Kok ('limit-durum' + $ek + '.json')
    $l = Read-Json $yol; if (-not $l) { $l = New-Object PSObject }
    $l | Add-Member -NotePropertyName $alan -NotePropertyValue ([pscustomobject]@{ used_percentage = 100; resets_at = $sifir }) -Force
    Save-Json $yol $l
}
function Test-Uzak { return [bool]([string]$env:CLAUDE_CODE_BRIDGE_SESSION_ID) }
function Test-AdayVar([string]$Hesap, [int]$Sinir) { return (@(Get-Hesaplar | Where-Object { $_.Ad -ne $Hesap -and $_.Doluluk -lt $Sinir }).Count -gt 0) }
function Get-Iz([string]$Metin) {
    $h = [Security.Cryptography.SHA256]::Create()
    return ([BitConverter]::ToString($h.ComputeHash($Utf8.GetBytes($Metin))) -replace '-', '').Substring(0, 16)
}
$Isaret = '[[REPOKURULUM-DEVIR]]'

if ($Mod -eq 'Not') {
    $sekme = [string]$env:REPOKURULUM_GECIS
    if ($sekme -notmatch '^\d{4,20}$') { exit 0 }
    $g = Read-Girdi
    $oturum = [string]$g.session_id
    $hesap = Get-GecerliHesap
    if (-not $g -or $g.agent_id -or $g.stop_hook_active -eq $true -or -not (Test-Ortam $sekme $oturum $hesap)) { exit 0 }
    $ayar = Read-Ayar
    if ($ayar.mod -eq 'kapali') { exit 0 }
    $sinir = Get-Esik $ayar (Get-Baglam $oturum)
    $y = (Get-Doluluk $hesap).Yuzde
    for ($i = 0; $i -lt 5 -and $y -lt $sinir -and $y -ge ($sinir - 6); $i++) { Start-Sleep -Milliseconds 300; $y = (Get-Doluluk $hesap).Yuzde }
    if ($y -lt $sinir -or $y -ge 98) { exit 0 }
    $asan = Get-Asanlar $hesap $sinir
    $kayit = Join-Path $Dizin ('istendi-' + $oturum + '-' + $hesap + '.json')
    $eskiKayit = Read-Json $kayit
    if ($eskiKayit -and ((Get-SimdiSn) - [long]$eskiKayit.zaman) -lt 600) { exit 0 }
    if ($asan.Count -eq 0 -or (Test-Kayitli $eskiKayit $asan) -or (Test-Kayitli (Read-Json (Join-Path $Dizin ('soruldu-' + $oturum + '-' + $hesap + '.json'))) $asan)) { exit 0 }
    if (-not (Test-AdayVar $hesap $sinir) -or -not (Get-ClaudeSureci)) { exit 0 }
    Save-Kayit $kayit $asan @{ iz = (Get-Iz ([string]$g.prompt_id + '|' + [string]$g.last_assistant_message)); zaman = (Get-SimdiSn) }
    if (-not (Test-Kayitli (Read-Json $kayit) $asan)) { exit 0 }
    $yarim = @(Get-YarimIsler ([string]$g.transcript_path) $g.background_tasks)
    $m = "Bu hesabin kullanim limiti %$([int]$y) doldu; birazdan baska bir hesapla ayni konusmaya devam edilecek ve onceki dusunme notlarin orada gorunmeyecek. SIMDI, hicbir arac kullanmadan, yalniz duz metin olarak kisa ve eksiksiz bir DEVIR NOTU yaz (Turkce karakterlerle, en fazla 60 satir). Ilk satir aynen $Isaret olsun, son satir [[DEVIR-SONU]] olsun. Basliklar: AMAC; KARARLAR VE NEDENLERI; BITEN; YARIM KALAN (dosya yolu ve kaldigi yer); SIRADAKI ADIMLAR; CALISAN YA DA DURAN AJAN/WORKFLOW (ad, amac, runId, args, sonucu nerede kullanilacak); DENENIP ISE YARAMAYANLAR; KULLANICININ KURALLARI. Anahtar, parola, token yazma; yalniz yerini soyle. Bilmedigini uydurma. Notun altina su cumleyi ekle: Birazdan hesap menusu acilacak; yazacagini menuden sonra yaz."
    if ($yarim.Count) { $m += ' Diskteki kayda gore bitmemis isler: ' + ($yarim -join ' | ') + '. Arka planda calisan isi durdurma. Is surdugu surece menu kendiliginden acilmaz; kullaniciya hemen gecmek isterse /gecis zorla yazabilecegini, ama calisan islerin duracagini soyle.' }
    if (Test-Uzak) {
        $hl = @(Get-Hesaplar | Where-Object { $_.Ad -ne $hesap } | ForEach-Object { $_.Ad + ' (5 saatlik kalan ' + $_.Bes.Metin + ', haftalik kalan ' + $_.Hafta.Metin + ')' })
        $m += ' Kullanici uzaktan (Remote Control) bagli; terminal menusunu goremez, menu acilmayacak. Son cumle olarak yukaridaki menu cumlesi yerine su hesaplari listele ve gecmek icin /gecis ve hesap adini yazmasini, sonra tarayicida o hesapla claude.ai/code adresini acmasini soyle: ' + ($hl -join '; ') + '.'
    }
    Write-Gunluk "Devir notu istendi ($hesap, %$([int]$y), esik $sinir, $oturum)"
    [Console]::OutputEncoding = $Utf8
    [Console]::Out.Write((ConvertTo-Json -Compress -Depth 4 ([pscustomobject]@{ hookSpecificOutput = [pscustomobject]@{ hookEventName = 'Stop'; additionalContext = $m } })))
    exit 0
}

if ($Mod -eq 'Dur') {
    $g = Read-Girdi
    if (-not $g) { exit 0 }
    $olay = [string]$g.hook_event_name
    if ($g.agent_id -and $olay -ne 'StopFailure') { exit 0 }
    $elle = $olay -eq 'UserPromptExpansion'
    $sekme = [string]$env:REPOKURULUM_GECIS
    $oturum = [string]$g.session_id
    $hesap = Get-GecerliHesap
    if ($elle -and [string]$g.command_name -ne 'gecis') { exit 0 }
    if (-not (Test-Ortam $sekme $oturum $hesap)) {
        if ($elle) { Write-Engel "Bu pencerede hesap gecisi yok. Claude'u ClaudeAc.bat, claude-hesap ya da Son Pencereler ile ac." }
        exit 0
    }
    New-Item -ItemType Directory -Force -Path $Dizin | Out-Null
    $ayar = Read-Ayar
    $tr = [string]$g.transcript_path
    if ($elle) {
        if (@(Get-Hesaplar).Count -lt 2) { Write-Engel "Giris yapilmis ikinci hesap yok. Yeni hesap eklemek icin yeni terminalde: claude-hesap <ad>"; exit 0 }
        $soz = @(([string]$g.command_args).Trim().ToLowerInvariant().Replace([string][char]0x0131, 'i').Replace([string][char]0x0130, 'i').Replace('i' + [string][char]0x0307, 'i') -split '\s+' | Where-Object { $_ })
        $zorla = $soz -contains 'zorla'
        $hedef = [string](@($soz | Where-Object { $_ -ne 'zorla' }) -join ' ')
        if ($hedef) {
            $uygun = @(Get-Hesaplar | ForEach-Object { [string]$_.Ad })
            if ($uygun -notcontains $hedef -or $hedef -eq $hesap) { Write-Engel ('Gecilebilecek hesaplar: ' + ((@($uygun | Where-Object { $_ -ne $hesap })) -join ', ') + '. Ornek: /gecis ' + @($uygun | Where-Object { $_ -ne $hesap })[0]); exit 0 }
        }
        $surec = Get-ClaudeSureci
        if (-not $surec) { Write-Engel 'Claude sureci bulunamadi; gecis yapilamadi.'; exit 0 }
        $isler = @(Get-Arka $oturum)
        if ($isler.Count -and -not $zorla -and ((Get-Doluluk $hesap).Yuzde -lt 99 -or @($isler | Where-Object { $_ -like 'shell*' }).Count)) {
            Write-Engel ('Arka planda calisan is var, gecersen durur: ' + ($isler -join '; ') + '. Bitmesini bekle ya da yine de gecmek icin: /gecis ' + ($hedef + ' zorla').Trim())
            exit 0
        }
        Save-Istek $g $sekme $hesap 'elle' (Get-Doluluk $hesap).Sifir $hedef
        Start-Process -FilePath ((Get-Process -Id $PID).Path) -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Mod Kapat -Deger ' + $surec) -WindowStyle Hidden
        if ($hedef) { Write-Engel ('Hesap degistiriliyor: ' + $hedef) } else { Write-Engel 'Hesap menusu aciliyor...' }
        exit 0
    }
    $not = Join-Path $Dizin ('devir-' + $oturum + '.md')
    $son = [string]$g.last_assistant_message
    $notMu = $olay -eq 'Stop' -and $son.Contains($Isaret)
    if ($notMu) {
        [IO.File]::WriteAllText($not, $son.Substring($son.IndexOf($Isaret)), $Utf8)
        Write-Gunluk "Devir notu kaydedildi ($($son.Length) karakter, $oturum)"
    }
    if ($g.effort.level -and -not $g.agent_id) { [IO.File]::WriteAllText((Join-Path $Dizin ('efor-' + $sekme + '.txt')), [string]$g.effort.level, $Utf8) }
    Get-ChildItem -LiteralPath $Dizin -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-14) } | Remove-Item -Force
    if ($olay -eq 'Stop') { Save-Json (Join-Path $Dizin ('arka-' + $oturum + '.json')) ([pscustomobject]@{ isler = @($g.background_tasks | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ tur = [string]$_.type; ad = (([string]$_.description + ' ' + [string]$_.name) -replace '[^\w\s.,:/()-]', ' ').Trim(); id = [string]$_.id } }) }) }
    if ($ayar.mod -eq 'kapali') { exit 0 }
    Start-Sleep -Seconds 3
    $sinir = Get-Esik $ayar (Get-Baglam $oturum)
    $durum = Get-Doluluk $hesap
    $neden = 'esik'
    if ($olay -eq 'StopFailure') {
        if ([string]$g.error -ne 'rate_limit') { exit 0 }
        $neden = 'limit'
        $metin = [string]$g.error_details + ' ' + $son
        if ($metin -match '(?i)not your usage limit|temporarily limiting') { Write-Gunluk "Gecici sunucu siniri; sorulmadi ($oturum)"; exit 0 }
        if ($g.agent_id) { if ($durum.Yuzde -lt 99) { exit 0 } }
        elseif ($durum.Yuzde -lt 90 -and $metin -notmatch "(?i)(session|weekly|5-hour|five-hour|usage|your) limit") {
            Write-Gunluk "Limit hatasi geldi ama kayitli kullanim %$([int]$durum.Yuzde); gecici sinir olabilir, sorulmadi ($oturum)"
            exit 0
        }
        if ($durum.Yuzde -lt 95) { Set-LimitDolu $hesap $metin; $durum = Get-Doluluk $hesap }
    } else {
        if ($durum.Yuzde -lt $sinir) { exit 0 }
        if (@($g.background_tasks | Where-Object { $_ }).Count -gt 0 -or @($g.session_crons | Where-Object { $_ }).Count -gt 0) { exit 0 }
        $asan = Get-Asanlar $hesap $sinir
        $sorulan = Join-Path $Dizin ('soruldu-' + $oturum + '-' + $hesap + '.json')
        if ($asan.Count -eq 0 -or (Test-Kayitli (Read-Json $sorulan) $asan)) { exit 0 }
        $istenen = Read-Json (Join-Path $Dizin ('istendi-' + $oturum + '-' + $hesap + '.json'))
        if (-not $notMu -and $istenen -and [string]$istenen.iz -eq (Get-Iz ([string]$g.prompt_id + '|' + $son))) { exit 0 }
        if (-not $notMu -and $durum.Yuzde -lt 98 -and -not (Test-Kayitli $istenen $asan)) { exit 0 }
    }
    if (Test-Uzak) {
        if ($neden -eq 'esik') { Save-Kayit $sorulan $asan $null }
        Write-Gunluk "Uzaktan baglanti acik; menu acilmadi, /gecis <ad> bekleniyor ($neden, $oturum)"
        exit 0
    }
    if (-not (Test-AdayVar $hesap $sinir)) { Write-Gunluk "Gecilecek uygun hesap yok ($hesap, $neden)"; exit 0 }
    $surec = Get-ClaudeSureci
    if (-not $surec) { exit 0 }
    if ($notMu) { Start-Sleep -Seconds 5 }
    $boy = Get-Boy $tr
    Start-Sleep -Seconds 2
    if ($boy -le 0 -or (Get-Boy $tr) -ne $boy -or -not (Test-Bosta $tr)) { Write-Gunluk "Claude calismaya devam ediyor, is bitince sorulacak ($oturum)"; exit 0 }
    $kilit = Join-Path $Dizin ('kilit-' + $sekme + '.txt')
    if ((Test-Path -LiteralPath $kilit) -and (Get-Item -LiteralPath $kilit).LastWriteTime -lt (Get-Date).AddSeconds(-60)) { Remove-Item -LiteralPath $kilit -Force }
    try { $fs = [IO.File]::Open($kilit, [IO.FileMode]::CreateNew); $fs.Dispose() } catch { Write-Gunluk "Menu zaten aciliyor ($oturum)"; exit 0 }
    if ($neden -eq 'esik') { Save-Kayit $sorulan $asan $null }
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
        if ([string]$i.secilen -and @(Get-Hesaplar | ForEach-Object { [string]$_.Ad }) -contains [string]$i.secilen) { $secim = @{ Ad = [string]$i.secilen; Devam = $false } }
        if (-not $secim -and [string]$i.neden -ne 'elle' -and (Read-Ayar).mod -eq 'otomatik') {
            $en = @(Get-Hesaplar | Where-Object { $_.Ad -ne [string]$i.eski -and $_.Doluluk -lt (Get-Esik (Read-Ayar) @{ Token = [long]$i.token }) } | Sort-Object Doluluk)[0]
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
        if ($i.uzak) { $arg += '--remote-control' }
        if ((Get-Boy ([string]$i.transkript)) -gt 0) { $arg += @('--resume', [string]$i.oturum) } 
        if ([string]$i.efor -match '^(low|medium|high|xhigh|max)$') { $arg += @('--effort', [string]$i.efor) }
        try {
            $u = Select-String -LiteralPath ([string]$i.transkript) -CaseSensitive -Pattern '"type":"ultra_effort_(enter|exit)"|"content":"<local-command-stdout>Ultracode (on|off)' | Select-Object -Last 1
            if ($u -and ($u.Matches[$u.Matches.Count - 1].Value -match 'enter|Ultracode on')) {
                $uy = Join-Path $Dizin 'ultra.json'; [IO.File]::WriteAllText($uy, '{"ultracode":true}', $Utf8); $arg += @('--settings', $uy)
            }
        } catch { }
        if ([long]$i.pencere -ge 450000) { $arg += @('--autocompact', [string][Math]::Min(1000000, [long]$i.pencere)) }
        $surdur = "Yarim kalan her workflow icin: YENIDEN YAZMA; Workflow aracini ayni scriptPath, ayni args ve resumeFromRunId ile cagir. scriptPath reddedilirse betigi Read ile oku, aynen script alanina ver, resumeFromRunId kalsin. Duran tek ajanlari agentId ile SendMessage kullanarak surdur; olmazsa yeniden baslat. Bir ajani yeniden baslatmadan once sonucunun zaten gelip gelmedigine ve dosyalarda (git status) ne degistigine bak; tamamlanmis isi tekrarlama."
        if ($arg.Count -gt 0 -and (Get-Boy ([string]$i.transkript)) -gt 0) {
            if ($yeni -ne [string]$i.eski) {
                $kay = 'Konusmadaki son mesajlari esas al.'
                if ([string]$i.devir) { $kay = 'Konusmadaki son DEVIR NOTU ve ondan SONRAKI mesajlari esas al (sonrakiler daha yenidir). Not konusmada gorunmuyorsa su dosyada (yazilma ' + (Get-Item -LiteralPath ([string]$i.devir)).LastWriteTime.ToString('dd.MM HH.mm') + '): ' + ([string]$i.devir).Replace('\', '/') + ' .' }
                if (@($i.arka).Count) { $kay += ' Hesap degisirken arka planda sunlar suruyordu, durmus ya da sahipsiz calisiyor olabilir: ' + (@($i.arka) -join '; ') + '.' }
                $arg += ('HESAP DEGISTI (konusma, amac ve proje ayni). SIMDI YALNIZ OZET VER: ben ozeti onaylayip devam yazana kadar ISE BASLAMA; dosya degistirme, komut, ajan ya da workflow calistirma. ' + $kay + ' Ozeti kisa ve sade Turkce ile su basliklarla yaz: NEREDE KALDIK (Amac, Biten, Yarim kalan, Duran ajan/workflow); SIMDI YAPACAGIM (numarali adimlar); EMIN OLMADIGIM (varsa). En sona sunu yaz: Dogruysa devam yaz, yanlissa duzelt. Duzeltirsem ozeti yenile ve yeniden onay iste. Onayimdan sonra gecerli: ' + $surdur + ' Simdi yalniz ozeti yaz ve onayimi bekle.')
            } elseif ($secim.Devam) {
                $arg += ('Kullanim limiti yuzunden ara verildi; hesap, konusma, amac ve proje ayni. Yarim kalan isine KALDIGIN YERDEN devam et; onay sorma. ' + $surdur)
            }
        }
        try { $Host.UI.RawUI.WindowTitle = 'Claude - ' + $yeni } catch { }
        Write-Host ''
        if ($yeni -ne [string]$i.eski) { Write-Host ('  Hesap degisti: ' + [string]$i.eski + ' -> ' + $yeni) -ForegroundColor Cyan; Write-Gunluk "Gecis: $($i.eski) -> $yeni ($($i.neden), $($i.oturum))" }
        Write-Host ''
        Remove-Item -LiteralPath (Join-Path $Dizin ('kilit-' + $sekme + '.txt')) -Force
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
    $em = '%90 (baglam 400 bin tokeni gectiyse %85)'; if ($a.esik -gt 0) { $em = '%' + $a.esik }
    Write-Host ('  Limit dolunca hesap gecisi: ' + $a.mod + ', esik ' + $em)
    if ($a.mod -eq 'otomatik') { Write-Host "  UYARI: Anthropic'in metinleri limitte sormadan hesap degistirmeye acikca izin vermiyor; hesap kisitlanma riski sende. Geri almak: claude-hesap gecis sor" -ForegroundColor Yellow }
    exit 0
}
