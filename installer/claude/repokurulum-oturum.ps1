# repokurulum
param(
    [string]$Mod,
    [string]$Devam,
    [string]$Ac,
    [string]$Kaldir,
    [string]$Adlandir,
    [string]$YeniAd,
    [switch]$Liste,
    [switch]$Sayi,
    [switch]$Baslangic,
    [switch]$BaslangicKur,
    [switch]$Kuru
)
$ErrorActionPreference = 'SilentlyContinue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Kok = Join-Path $env:LOCALAPPDATA 'RepoKurulum'
$Dizin = Join-Path $Kok 'oturumlar'
$AyarDosya = Join-Path $Kok 'oturum-ayar.json'
$Gun = 7
if ($env:REPOKURULUM_OTURUM_GUN -match '^\d+$') { $Gun = [int]$env:REPOKURULUM_OTURUM_GUN }
$KuruMu = [bool]$Kuru -or $env:CLAUDEAC_KURU -eq '1'
$Vbs = Join-Path $env:USERPROFILE '.claude\repokurulum-oturum.vbs'
$BasKisayol = Join-Path ([Environment]::GetFolderPath('Startup')) 'RepoKurulum Son Pencereler.lnk'
$Epoch = New-Object DateTime(1970, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc))
$script:AcilisModu = $false
$script:Durumlar = @()

function Get-Ms($t) { return [long]((([datetime]$t).ToUniversalTime() - $Epoch).TotalMilliseconds) }
function Get-Simdi { return (Get-Ms (Get-Date)) }
function Test-Kimlik([string]$s) { return ($s -match '^[A-Za-z0-9_-]{8,80}$') }
function Get-KayitYolu([string]$Id) { return (Join-Path $Dizin ($Id + '.json')) }
function Read-Json([string]$Yol) {
    if (-not $Yol -or -not (Test-Path -LiteralPath $Yol)) { return $null }
    try { return ([IO.File]::ReadAllText($Yol, [Text.Encoding]::UTF8) | ConvertFrom-Json) } catch { return $null }
}
function Read-Kayit([string]$Id) {
    if (-not (Test-Kimlik $Id)) { return $null }
    return (Read-Json (Get-KayitYolu $Id))
}
function Save-Kayit($k) {
    New-Item -ItemType Directory -Force -Path $Dizin | Out-Null
    $y = Get-KayitYolu ([string]$k.id)
    $g = $y + '.' + $PID + '.tmp'
    $metin = $k | ConvertTo-Json -Depth 6
    try {
        [IO.File]::WriteAllText($g, $metin, $Utf8)
        Move-Item -LiteralPath $g -Destination $y -Force -ErrorAction Stop
    } catch {
        try { [IO.File]::WriteAllText($y, $metin, $Utf8) } catch { }
        Remove-Item -LiteralPath $g -Force -ErrorAction SilentlyContinue
    }
}
function Set-Alan($k, [string]$Ad, $Deger) { $k | Add-Member -NotePropertyName $Ad -NotePropertyValue $Deger -Force }
function Read-Girdi {
    try {
        $st = [Console]::OpenStandardInput()
        $ms = New-Object IO.MemoryStream
        $st.CopyTo($ms)
        $m = $Utf8.GetString($ms.ToArray())
        if ($m.Length -gt 0 -and $m[0] -eq [char]0xFEFF) { $m = $m.Substring(1) }
        return ($m | ConvertFrom-Json)
    } catch { return $null }
}
function Read-Ayar {
    $a = Read-Json $AyarDosya
    if (-not $a) { $a = [pscustomobject]@{ baslangic = $true } }
    return $a
}
function Save-Ayar($a) {
    New-Item -ItemType Directory -Force -Path $Kok | Out-Null
    [IO.File]::WriteAllText($AyarDosya, ($a | ConvertTo-Json -Depth 4), $Utf8)
}
function Set-Baslangic([bool]$Acik) {
    if (-not $Acik) { Remove-Item -LiteralPath $BasKisayol -Force -ErrorAction SilentlyContinue; return }
    if (-not (Test-Path -LiteralPath $Vbs)) { return }
    New-Item -ItemType Directory -Force -Path (Split-Path $BasKisayol) | Out-Null
    $ws = New-Object -ComObject WScript.Shell
    $l = $ws.CreateShortcut($BasKisayol)
    $l.TargetPath = Join-Path $env:WINDIR 'System32\wscript.exe'
    $l.Arguments = '"' + $Vbs + '"'
    $l.WorkingDirectory = $env:USERPROFILE
    $l.Description = 'Repo Kurulum: kapanan Claude pencerelerini geri acmayi sor'
    $l.Save()
}

function Get-Sahip {
    if ($env:REPOKURULUM_OTURUM_SAHIP -match '^\d+$') {
        $n = [int]$env:REPOKURULUM_OTURUM_SAHIP
        $p = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $n)
        if ($p) { return [pscustomobject]@{ No = $n; Bas = (Get-Ms $p.CreationDate); Komut = [string]$p.CommandLine } }
        return [pscustomobject]@{ No = $n; Bas = 0; Komut = '' }
    }
    $tablo = @{}
    foreach ($p in @(Get-CimInstance Win32_Process -Property ProcessId, ParentProcessId, Name, CommandLine, CreationDate)) { $tablo[[int]$p.ProcessId] = $p }
    $s = $tablo[[int]$PID]
    for ($i = 0; $s -and $i -lt 16; $i++) {
        $u = $tablo[[int]$s.ParentProcessId]
        if (-not $u -or [int]$u.ProcessId -eq [int]$s.ProcessId) { break }
        if ($u.CreationDate -and $s.CreationDate -and $u.CreationDate -gt $s.CreationDate) { break }
        if ([string]$u.Name -match '^(claude|node|bun)') { return [pscustomobject]@{ No = [int]$u.ProcessId; Bas = (Get-Ms $u.CreationDate); Komut = [string]$u.CommandLine } }
        $s = $u
    }
    return $null
}
function Get-Hesap {
    $cfg = [string]$env:CLAUDE_CONFIG_DIR
    if ($env:REPOKURULUM_GLM_SEKME -eq '1') { return @('glm', 'glm', $cfg) }
    if (-not $cfg.Trim()) { return @('claude', 'ana', '') }
    $tam = $cfg.Trim().TrimEnd('\', '/')
    try { $tam = [IO.Path]::GetFullPath($tam) } catch { }
    if ((Split-Path $tam -Leaf) -eq '.claude-glm') { return @('glm', 'glm', $tam) }
    if ((Split-Path $tam -Parent) -eq (Join-Path $env:USERPROFILE '.claude-hesaplar')) { return @('claude', (Split-Path $tam -Leaf), $tam) }
    if ($tam -eq (Join-Path $env:USERPROFILE '.claude')) { return @('claude', 'ana', '') }
    return @('claude', 'ozel', $tam)
}

function Read-Bayt($fs, [long]$n) {
    $b = New-Object byte[] $n
    $o = 0
    while ($o -lt $n) {
        $r = $fs.Read($b, $o, [int]($n - $o))
        if ($r -le 0) { break }
        $o += $r
    }
    return $Utf8.GetString($b, 0, $o)
}
function Read-Parca([string]$Yol) {
    $fs = $null
    try {
        $fs = New-Object IO.FileStream($Yol, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite, Delete'))
        $boy = $fs.Length
        $sinir = 3MB
        if ($boy -le 2 * $sinir) { return @((Read-Bayt $fs $boy), '') }
        $bas = Read-Bayt $fs $sinir
        [void]$fs.Seek(-$sinir, [IO.SeekOrigin]::End)
        return @($bas, (Read-Bayt $fs $sinir))
    } catch { return @('', '') } finally { if ($fs) { $fs.Dispose() } }
}
function Get-JsonDize([string]$v) { try { return [regex]::Unescape($v) } catch { return $v } }
function Get-Tek([string]$s, [int]$Uz) {
    $t = ([string]$s -replace '\s+', ' ').Trim()
    if ($t.Length -gt $Uz) { $t = $t.Substring(0, $Uz - 3).TrimEnd() + '...' }
    return $t
}
function Read-Transkript([string]$Yol) {
    $s = @{ ozel = ''; ai = ''; son = ''; ilk = ''; dal = ''; cwd = '' }
    if (-not $Yol -or -not (Test-Path -LiteralPath $Yol)) { return $s }
    $p = Read-Parca $Yol
    $rx = [regex]'"(customTitle|aiTitle|lastPrompt|gitBranch|cwd)"\s*:\s*"((?:[^"\\]|\\.)*)"'
    foreach ($m in $rx.Matches($p[0] + "`n" + $p[1])) {
        $v = $m.Groups[2].Value
        if (-not $v) { continue }
        $ad = @{ customTitle = 'ozel'; aiTitle = 'ai'; lastPrompt = 'son'; gitBranch = 'dal'; cwd = 'cwd' }[$m.Groups[1].Value]
        $s[$ad] = $v
    }
    $rxIlk = [regex]'"role"\s*:\s*"user"\s*,\s*"content"\s*:\s*(?:"((?:[^"\\]|\\.)*)"|\[\s*\{\s*"type"\s*:\s*"text"\s*,\s*"text"\s*:\s*"((?:[^"\\]|\\.)*)")'
    foreach ($satir in ($p[0] -split "`n")) {
        if ($satir -notmatch '"type"\s*:\s*"user"' -or $satir -match '"isMeta"\s*:\s*true' -or $satir -match '"isCompactSummary"\s*:\s*true') { continue }
        $m = $rxIlk.Match($satir)
        if (-not $m.Success) { continue }
        $v = $m.Groups[1].Value
        if (-not $v) { $v = $m.Groups[2].Value }
        $v = Get-JsonDize $v
        if (-not $v.Trim() -or $v.TrimStart().StartsWith('<')) { continue }
        $s.ilk = $v
        break
    }
    foreach ($a in @('ozel', 'ai', 'son', 'dal', 'cwd')) { if ($s[$a]) { $s[$a] = Get-JsonDize $s[$a] } }
    return $s
}
function Test-CikisKomutu([string]$Yol) {
    if (-not $Yol -or -not (Test-Path -LiteralPath $Yol)) { return $false }
    $fs = $null
    $metin = ''
    try {
        $fs = New-Object IO.FileStream($Yol, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]'ReadWrite, Delete'))
        $n = [long][Math]::Min([long]$fs.Length, [long]65536)
        [void]$fs.Seek(-$n, [IO.SeekOrigin]::End)
        $metin = Read-Bayt $fs $n
    } catch { return $false } finally { if ($fs) { $fs.Dispose() } }
    $satirlar = $metin -split "`n"
    for ($i = $satirlar.Count - 1; $i -ge 0; $i--) {
        $s = $satirlar[$i]
        if ($s -match '"type"\s*:\s*"system"') {
            if ($s -match '"subtype"\s*:\s*"local_command"' -and $s -match '<command-name>/(exit|quit)</command-name>') { return $true }
            continue
        }
        if ($s -notmatch '"type"\s*:\s*"user"' -or $s -match '"isMeta"\s*:\s*true' -or $s -match '<local-command-std(out|err)>') { continue }
        return ($s -match '<command-name>/(exit|quit)</command-name>')
    }
    return $false
}
function Get-Repo([string]$Klasor) {
    $d = $Klasor
    for ($i = 0; $d -and $i -lt 40; $i++) {
        $g = Join-Path $d '.git'
        if (Test-Path -LiteralPath $g) {
            $gd = $g
            if (-not (Test-Path -LiteralPath $g -PathType Container)) {
                $icerik = [IO.File]::ReadAllText($g)
                if ($icerik -match 'gitdir:\s*(.+)') { $gd = $Matches[1].Trim(); if (-not [IO.Path]::IsPathRooted($gd)) { $gd = Join-Path $d $gd } }
            }
            $dal = ''
            $head = Join-Path $gd 'HEAD'
            if (Test-Path -LiteralPath $head) {
                $h = [IO.File]::ReadAllText($head).Trim()
                if ($h -match '^ref:\s*refs/heads/(.+)$') { $dal = $Matches[1] } elseif ($h.Length -ge 7) { $dal = $h.Substring(0, 7) }
            }
            $ortak = $gd
            $cd = Join-Path $gd 'commondir'
            if (Test-Path -LiteralPath $cd) { $ortak = Join-Path $gd ([IO.File]::ReadAllText($cd).Trim()) }
            $ad = Split-Path $d -Leaf
            $cfg = Join-Path $ortak 'config'
            if (Test-Path -LiteralPath $cfg) {
                $m = [regex]::Match([IO.File]::ReadAllText($cfg), '\[remote "origin"\][^\[]*?url\s*=\s*(\S+)')
                if ($m.Success) {
                    $m2 = [regex]::Match(($m.Groups[1].Value -replace '\.git$', ''), '[:/]([^/:]+/[^/:]+)$')
                    if ($m2.Success) { $ad = $m2.Groups[1].Value }
                }
            }
            return @{ Ad = $ad; Dal = $dal }
        }
        $ust = Split-Path $d -Parent
        if (-not $ust -or $ust -eq $d) { break }
        $d = $ust
    }
    return $null
}
function Get-Klasor($k, $t) {
    $adaylar = @(@([string]$k.klasor, [string]$t.cwd) | Where-Object { $_ })
    $tr = [string]$k.transkript
    if ($tr) {
        $proje = Split-Path (Split-Path $tr -Parent) -Leaf
        foreach ($a in $adaylar) { if (($a -replace '[^a-zA-Z0-9]', '-') -eq $proje -and (Test-Path -LiteralPath $a -PathType Container)) { return $a } }
    }
    foreach ($a in $adaylar) { if (Test-Path -LiteralPath $a -PathType Container) { return $a } }
    return ''
}
function Get-TemizAd([string]$s) { return (Get-Tek ($s -replace '[\x00-\x1f\x7f]', ' ') 80) }
function Set-OturumAdi([string]$Id, [string]$Ad) {
    $k = Read-Kayit $Id
    if (-not $k) { return $false }
    $t = Read-Transkript ([string]$k.transkript)
    Set-Alan $k 'ad' (Get-TemizAd $Ad)
    Set-Alan $k 'ad_claude' ([string]$t.ozel)
    Save-Kayit $k
    return $true
}
function Save-OtoAd($Kayit, $Bilgi) {
    if (-not $Bilgi.OtoAday -or $Kayit.oto_ad) { return }
    $k = Read-Kayit ([string]$Kayit.id)
    if (-not $k -or $k.oto_ad) { return }
    Set-Alan $k 'oto_ad' $Bilgi.OtoAday
    Save-Kayit $k
}
function Get-Bilgi($k) {
    $t = Read-Transkript ([string]$k.transkript)
    $aday = @([string]$k.baslik, $t.ai, $t.ilk) | Where-Object { $_ -and $_.Trim() } | Select-Object -First 1
    $ad = [string]$k.ad
    if ($ad -and $t.ozel -and [string]$t.ozel -cne [string]$k.ad_claude -and [string]$t.ozel -cne $ad) { $ad = '' }
    $baslik = @($ad, $t.ozel, [string]$k.oto_ad, $aday, $t.son) | Where-Object { $_ -and $_.Trim() } | Select-Object -First 1
    if (-not $baslik) { $baslik = '(adsiz konusma)' }
    $klasor = Get-Klasor $k $t
    $r = $null
    if ($klasor) { $r = Get-Repo $klasor }
    $dal = $t.dal
    if (-not $dal -and $r) { $dal = $r.Dal }
    $repo = ''
    if ($r) { $repo = $r.Ad; if ($dal) { $repo += ' @ ' + $dal } }
    $tur = 'Claude ' + [string]$k.hesap
    if ([string]$k.tur -eq 'glm') { $tur = 'GLM'; if ($k.model) { $tur += ' ' + [string]$k.model } }
    $yer = $klasor
    if (-not $yer) { $yer = [string]$k.klasor + ' (klasor yok)' }
    return [pscustomobject]@{ Baslik = (Get-Tek $baslik 90); Adli = [bool]$ad; OtoAday = (Get-Tek $aday 90); Son = (Get-Tek $t.son 160); Klasor = $klasor; Yer = $yer; Repo = $repo; Tur = $tur }
}
function Format-Zaman([long]$Ms) {
    $t = $Epoch.AddMilliseconds($Ms).ToLocalTime()
    $ic = [Globalization.CultureInfo]::InvariantCulture
    $bugun = (Get-Date).Date
    if ($t.Date -eq $bugun) { return ('bugun ' + $t.ToString('HH:mm', $ic)) }
    if ($t.Date -eq $bugun.AddDays(-1)) { return ('dun ' + $t.ToString('HH:mm', $ic)) }
    return $t.ToString('dd.MM HH:mm', $ic)
}

function Get-Gruplar($Kayitlar) {
    $grup = @{}
    $pidler = @{}
    foreach ($k in $Kayitlar) {
        $id = [string]$k.id
        $bas = [long]$k.sahip_bas
        if ($bas -le 0) { $grup[$id] = 'id|' + $id; continue }
        $no = [string]$k.sahip
        $anahtar = ''
        if ($pidler.ContainsKey($no)) { foreach ($e in $pidler[$no]) { if ([Math]::Abs([long]$e[0] - $bas) -lt 3000) { $anahtar = [string]$e[1]; break } } }
        else { $pidler[$no] = New-Object System.Collections.ArrayList }
        if (-not $anahtar) { $anahtar = $no + '|' + $bas; [void]$pidler[$no].Add(@($bas, $anahtar)) }
        $grup[$id] = $anahtar
    }
    return $grup
}
function Test-Canli($k) {
    if ([long]$k.sahip_bas -le 0) { return $false }
    $p = Get-Process -Id ([int]$k.sahip) -ErrorAction SilentlyContinue
    if (-not $p) { return $false }
    try { return ([Math]::Abs((Get-Ms $p.StartTime) - [long]$k.sahip_bas) -lt 3000) } catch { return $true }
}
function Get-Oturumlar {
    $simdi = Get-Simdi
    $sinir = $simdi - [long]$Gun * 86400000
    $silSinir = $simdi - 30L * 86400000
    $kayitlar = New-Object System.Collections.Generic.List[object]
    if (Test-Path -LiteralPath $Dizin) {
        foreach ($f in @(Get-ChildItem -LiteralPath $Dizin -Filter '*.json' -File)) {
            $k = Read-Json $f.FullName
            if ($k -and (Test-Kimlik ([string]$k.id))) { $kayitlar.Add($k) }
        }
    }
    $gruplar = Get-Gruplar $kayitlar
    $canli = @{}
    $enSon = @{}
    foreach ($k in $kayitlar) {
        $a = $gruplar[[string]$k.id]
        if (-not $canli.ContainsKey($a)) { $canli[$a] = Test-Canli $k }
        if (-not $enSon.ContainsKey($a) -or [long]$k.son -gt [long]$enSon[$a]) { $enSon[$a] = [long]$k.son }
    }
    $sonuc = New-Object System.Collections.Generic.List[object]
    foreach ($k in $kayitlar) {
        $a = $gruplar[[string]$k.id]
        $tr = [string]$k.transkript
        $var = [bool]($tr -and (Test-Path -LiteralPath $tr))
        $etk = [long]$k.son
        if ($var) { $etk = [Math]::Max($etk, (Get-Ms (Get-Item -LiteralPath $tr).LastWriteTime)) }
        $c = [bool]$canli[$a]
        if (-not $c -and $etk -lt $silSinir) { Remove-Item -LiteralPath (Get-KayitYolu ([string]$k.id)) -Force -ErrorAction SilentlyContinue; continue }
        $gecerli = [long]$k.son -ge [long]$enSon[$a]
        $d = 'kapali'
        if ($c -and $gecerli) { $d = 'acik' }
        elseif (-not $var) { $d = 'bos' }
        elseif ($etk -lt $sinir) { $d = 'eski' }
        elseif ($k.acik -eq $true -and $gecerli) { $d = 'acilabilir' }
        $sonuc.Add([pscustomobject]@{ Kayit = $k; Durum = $d; Etkinlik = $etk })
    }
    return $sonuc
}
function Get-Isaretliler($Kume) {
    $ac = @($Kume | Where-Object { $_.Durum -eq 'acilabilir' })
    if ($ac.Count -eq 0) { return @() }
    $son = [long](($ac | ForEach-Object { if ([long]$_.Kayit.bitis -gt 0) { [long]$_.Kayit.bitis } else { [long]$_.Etkinlik } } | Measure-Object -Maximum).Maximum)
    return @($ac | Where-Object { ([long]$_.Kayit.bitis -le 0 -and [long]$_.Etkinlik -ge ($son - 2 * 86400000)) -or ([long]$_.Kayit.bitis -gt 0 -and [long]$_.Kayit.bitis -ge ($son - 600000)) } | ForEach-Object { [string]$_.Kayit.id })
}

function Find-Wt {
    $w = (Get-Command wt.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if (-not $w) { $a = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe'; if (Test-Path -LiteralPath $a) { $w = $a } }
    return $w
}
function Get-Kodlu([string]$Id) {
    $kod = '& (Join-Path $env:USERPROFILE ''.claude\repokurulum-oturum.ps1'') -Devam ''' + $Id + ''''
    return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($kod))
}
function Get-SekmeAdi($k, [string]$On) {
    $bl = Get-Bilgi $k
    $b = [string]$bl.Baslik
    $b = (($b -replace '[";\\`]', ' ') -replace '[\x00-\x1f]', ' ' -replace '\s+', ' ').Trim()
    if ($bl.Adli -and $b) { return ('--title "' + $b + '" --suppressApplicationTitle') }
    if ($b.Length -gt 36) { $b = $b.Substring(0, 36).TrimEnd() + '...' }
    return ('--title "' + $On + ': ' + $b + '"')
}
function Open-Oturumlar([string[]]$Idler) {
    $wt = Find-Wt
    if (-not $wt -and $KuruMu) { $wt = 'wt.exe' }
    $gruplar = @{ claude = @(); glm = @() }
    foreach ($id in $Idler) {
        $k = Read-Kayit $id
        if (-not $k) { continue }
        if ([string]$k.tur -eq 'glm') { $gruplar.glm += $k } else { $gruplar.claude += $k }
    }
    $say = 0
    foreach ($t in @('claude', 'glm')) {
        $ks = @($gruplar[$t])
        if ($ks.Count -eq 0) { continue }
        $renk = '#D97757'; $on = 'Claude'
        if ($t -eq 'glm') { $renk = '#2563EB'; $on = 'GLM' }
        if ($wt) {
            $parca = @()
            foreach ($k in $ks) { $parca += ('new-tab ' + (Get-SekmeAdi $k $on) + ' --tabColor ' + $renk + ' powershell.exe -NoExit -NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + (Get-Kodlu ([string]$k.id))) }
            $arg = '-w ' + $t + ' ' + ($parca -join ' ; ')
            if ($KuruMu) { Write-Output ('KURU CALISMA: wt ' + $arg) }
            else {
                if ($say -gt 0) { Start-Sleep -Milliseconds 1200 }
                Start-Process -FilePath $wt -ArgumentList $arg
            }
        } else {
            foreach ($k in $ks) {
                $arg = '-NoExit -NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + (Get-Kodlu ([string]$k.id))
                if ($KuruMu) { Write-Output ('KURU CALISMA: powershell.exe ' + $arg) }
                else { Start-Process -FilePath 'powershell.exe' -ArgumentList $arg; Start-Sleep -Milliseconds 300 }
            }
        }
        $say += $ks.Count
    }
}
function Set-Kaldir([string[]]$Idler) {
    foreach ($id in $Idler) {
        $k = Read-Kayit $id
        if (-not $k) { continue }
        Set-Alan $k 'acik' $false
        Set-Alan $k 'neden' 'kaldirildi'
        Save-Kayit $k
    }
}

if ($Mod -eq 'Basla') {
    $g = Read-Girdi
    if (-not $g -or $g.agent_id) { exit 0 }
    $id = [string]$g.session_id
    if (-not (Test-Kimlik $id)) { exit 0 }
    if ($env:REPOKURULUM_GLM -eq '1' -and $env:REPOKURULUM_GLM_SEKME -ne '1') { exit 0 }
    $sahip = Get-Sahip
    if (-not $sahip) { exit 0 }
    if ($sahip.Komut -match '(^|\s)(-p|--print)(\s|$)|--output-format|--input-format|--sdk-url') { exit 0 }
    $h = Get-Hesap
    $eski = Read-Kayit $id
    $simdi = Get-Simdi
    $ilk = $simdi
    if ($eski -and [long]$eski.ilk -gt 0) { $ilk = [long]$eski.ilk }
    $k = [pscustomobject][ordered]@{
        id = $id; tur = $h[0]; hesap = $h[1]; profil = $h[2]; model = ''; efor = ''
        klasor = [string]$g.cwd; transkript = [string]$g.transcript_path
        sahip = $sahip.No; sahip_bas = $sahip.Bas
        acik = $true; ilk = $ilk; son = $simdi; kaynak = [string]$g.source
        bitis = 0; neden = ''; teklif = 0; baslik = [string]$g.session_title
        ad = ''; ad_claude = ''; oto_ad = ''
    }
    $kaynakKayit = $eski
    if (-not $eski) {
        if ([string]$g.source -eq 'clear') {
            $kaynakKayit = @(Get-ChildItem -LiteralPath $Dizin -Filter '*.json' -File | ForEach-Object { Read-Json $_.FullName } | Where-Object { $_ -and [long]$_.sahip -eq [long]$sahip.No -and [Math]::Abs([long]$_.sahip_bas - [long]$sahip.Bas) -lt 3000 } | Sort-Object { [long]$_.son } -Descending)[0]
        } elseif ([string]$g.source -eq 'resume') { $kaynakKayit = Read-Kayit ([string]$env:REPOKURULUM_OTURUM_DEVAM) }
    }
    if ($kaynakKayit) {
        $k.ad = [string]$kaynakKayit.ad
        if ($eski) { $k.ad_claude = [string]$eski.ad_claude; $k.oto_ad = [string]$eski.oto_ad }
    }
    if ($h[0] -eq 'glm') { $k.model = [string]$env:GLM_MODEL; $k.efor = [string]$env:REPOKURULUM_GLM_EFOR }
    Save-Kayit $k
    exit 0
}
if ($Mod -eq 'Bitir') {
    $g = Read-Girdi
    if (-not $g -or $g.agent_id) { exit 0 }
    $k = Read-Kayit ([string]$g.session_id)
    if (-not $k) { exit 0 }
    $neden = [string]$g.reason
    Set-Alan $k 'bitis' (Get-Simdi)
    Set-Alan $k 'neden' $neden
    if ((@('clear', 'resume', 'logout', 'prompt_input_exit') -contains $neden) -or (Test-CikisKomutu ([string]$g.transcript_path))) { Set-Alan $k 'acik' $false }
    Save-Kayit $k
    exit 0
}
if ($BaslangicKur) {
    if ((Read-Ayar).baslangic -ne $false) { Set-Baslangic $true }
    exit 0
}
if ($Adlandir) {
    if (Set-OturumAdi $Adlandir $YeniAd) { Write-Output ('Ad: ' + (Get-Bilgi (Read-Kayit $Adlandir)).Baslik); exit 0 }
    Write-Output ('Konusma kaydi bulunamadi: ' + $Adlandir)
    exit 1
}
if ($Kaldir) {
    Set-Kaldir @($Kaldir -split '[,; ]+' | Where-Object { Test-Kimlik $_ })
    exit 0
}
if ($Ac) {
    if ($Ac -eq 'son') { $idler = @(Get-Isaretliler (Get-Oturumlar)) }
    elseif ($Ac -eq 'hepsi') { $idler = @(Get-Oturumlar | Where-Object { $_.Durum -eq 'acilabilir' } | Sort-Object Etkinlik -Descending | ForEach-Object { [string]$_.Kayit.id }) }
    else { $idler = @($Ac -split '[,; ]+' | Where-Object { Test-Kimlik $_ }) }
    if ($idler.Count -eq 0) { Write-Output 'Geri acilacak pencere yok.'; exit 0 }
    Open-Oturumlar $idler
    exit 0
}
if ($Liste -or $Sayi) {
    $l = @(Get-Oturumlar)
    if ($Sayi) { Write-Output (@($l | Where-Object { $_.Durum -eq 'acilabilir' }).Count); exit 0 }
    try { [Console]::OutputEncoding = $Utf8 } catch { }
    $isaretli = @(Get-Isaretliler $l)
    $etiket = @{ acilabilir = 'ACILABILIR'; acik = 'ACIK'; kapali = 'KAPALI' }
    foreach ($o in @($l | Sort-Object Etkinlik -Descending)) {
        if (-not $etiket.ContainsKey($o.Durum)) { continue }
        $b = Get-Bilgi $o.Kayit
        if ($o.Durum -ne 'acik') { Save-OtoAd $o.Kayit $b }
        $isaret = '-'
        if ($isaretli -contains [string]$o.Kayit.id) { $isaret = '*' }
        Write-Output ('{0,-10} {1} {2} [{3}] {4} | {5} | {6} | {7}' -f $etiket[$o.Durum], $isaret, $o.Kayit.id, $b.Tur, $b.Baslik, $b.Yer, $b.Repo, (Format-Zaman $o.Etkinlik))
    }
    exit 0
}
if ($Devam) {
    try { $Host.UI.RawUI.WindowTitle = 'Claude - geri aciliyor' } catch { }
    $k = Read-Kayit $Devam
    if (-not $k) { Write-Host ('  [HATA] Konusma kaydi bulunamadi: ' + $Devam) -ForegroundColor Red; exit 1 }
    $env:REPOKURULUM_OTURUM_DEVAM = $Devam
    $b = Get-Bilgi $k
    $klasor = $b.Klasor
    if (-not $klasor) { Write-Host ('  [UYARI] Klasor bulunamadi: ' + [string]$k.klasor + ' - kullanici klasorunde aciliyor') -ForegroundColor Yellow; $klasor = $env:USERPROFILE }
    $env:PATH = $env:PATH + ';' + (Join-Path $env:USERPROFILE '.local\bin') + ';' + (Join-Path $env:APPDATA 'npm')
    Write-Host ''
    Write-Host ('  Konusma: ' + $b.Baslik) -ForegroundColor Cyan
    Write-Host ('  Klasor : ' + $klasor)
    if ($b.Repo) { Write-Host ('  Repo   : ' + $b.Repo) }
    if ($b.Son) { Write-Host ('  Son mesajin: ' + $b.Son) -ForegroundColor DarkGray }
    if ([string]$k.tur -eq 'glm') {
        $ga = Join-Path $env:USERPROFILE '.claude\repokurulum-glm-ac.ps1'
        if (-not (Test-Path -LiteralPath $ga)) { Write-Host '  [HATA] GLM penceresi kurulu degil: Repo Kurulum > GLM sekmesi' -ForegroundColor Red; exit 1 }
        $gay = Read-Json (Join-Path $Kok 'glm-ayar.json')
        $model = [string]$k.model
        if (-not $model -and $gay) { $model = [string]$gay.model }
        $efor = [string]$k.efor
        if (-not $efor -and $gay) { $efor = [string]$gay.efor }
        if (-not $efor) { $efor = 'medium' }
        $p = @{ Klasor = $klasor; Oturum = [string]$k.id; Efor = $efor }
        if ($model) { $p.Model = $model }
        if ($KuruMu) { $p.Kuru = $true }
        & $ga @p
        exit $LASTEXITCODE
    }
    $h = [string]$k.hesap
    if (-not $h) { $h = 'ana' }
    Write-Host ('  Hesap  : ' + $h)
    if ($h -eq 'ana') { Remove-Item Env:\CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }
    elseif ($h -eq 'ozel') { $env:CLAUDE_CONFIG_DIR = [string]$k.profil }
    else {
        $hb = Join-Path $env:USERPROFILE '.claude\repokurulum-hesap.ps1'
        $yol = ''
        if (Test-Path -LiteralPath $hb) { $yol = [string](@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $hb -Ad $h) | Where-Object { $_ } | Select-Object -Last 1) }
        if (-not $yol) { $yol = [string]$k.profil }
        $env:CLAUDE_CONFIG_DIR = $yol
    }
    Set-Location -LiteralPath $klasor
    try { $Host.UI.RawUI.WindowTitle = 'Claude - ' + $h + ' - ' + $b.Baslik } catch { }
    Write-Host '  (Cikmak icin Claude icinde /exit yaz)'
    Write-Host ''
    if ($KuruMu) { Write-Output ('KURU CALISMA: claude --resume ' + [string]$k.id + ' HESAP=' + $h + ' CLAUDE_CONFIG_DIR=' + $env:CLAUDE_CONFIG_DIR + ' KLASOR=' + $klasor); exit 0 }
    $env:CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG = '1'
    $env:REPOKURULUM_GECIS = [string](Get-Random -Minimum 100000000 -Maximum 2000000000)
    & claude --resume ([string]$k.id)
    $gecis = Join-Path $env:USERPROFILE '.claude\repokurulum-gecis.ps1'
    if (Test-Path -LiteralPath (Join-Path $Kok ('gecis\istek-' + $env:REPOKURULUM_GECIS + '.json'))) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gecis -Mod Sonra }
    Write-Host ''
    Write-Host '  Claude kapandi. Bu sekmeyi kapatabilirsin.'
    exit 0
}

if ($Baslangic) {
    if ($env:REPOKURULUM_ARAYUZ_TEST -ne '1') { Start-Sleep -Seconds 20 }
    if (@(Get-Oturumlar | Where-Object { $_.Durum -eq 'acilabilir' -and [long]$_.Kayit.teklif -le 0 }).Count -eq 0) { exit 0 }
    $script:AcilisModu = $true
}

$mx = New-Object System.Threading.Mutex($false, 'Local\RepoKurulumSonPencereler')
$tek = $true
try { $tek = $mx.WaitOne(0) } catch { $tek = $true }
if (-not $tek) { exit 0 }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Son pencereleri ac (Claude / GLM)'
$form.Size = New-Object System.Drawing.Size(1040, 540)
$form.MinimumSize = New-Object System.Drawing.Size(720, 360)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
if ($script:AcilisModu) { $form.TopMost = $true }

$ust = New-Object System.Windows.Forms.Label
$ust.Dock = 'Top'; $ust.Height = 54
$ust.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 0)
$ust.Text = "Bilgisayar ya da pencere kapanirken acik kalan Claude ve GLM konusmalari. Isaretlileri ac: her biri kendi klasorunde, kendi hesabiyla, ayni konusmadan devam eder.`r`n/exit ile kapattigin konusmalar 'Kapatilanlari da goster' ile gorunur. Ad vermek icin satiri secip 'Adini Degistir'e (ya da F2'ye) bas; ad kalici olur ve sekmede de o yazar."

$lv = New-Object System.Windows.Forms.ListView
$lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true; $lv.Dock = 'Fill'
$lv.HideSelection = $false; $lv.ShowItemToolTips = $true
foreach ($s in @(@('Konusma', 330), @('Tur / hesap', 120), @('Klasor', 260), @('Repo', 180), @('Son etkinlik', 100))) { [void]$lv.Columns.Add($s[0], $s[1]) }

$bilgi = New-Object System.Windows.Forms.Label
$bilgi.Dock = 'Bottom'; $bilgi.Height = 24
$bilgi.Padding = New-Object System.Windows.Forms.Padding(10, 4, 10, 0)

$alt = New-Object System.Windows.Forms.FlowLayoutPanel
$alt.Dock = 'Bottom'; $alt.AutoSize = $true; $alt.AutoSizeMode = 'GrowAndShrink'
$alt.Padding = New-Object System.Windows.Forms.Padding(6)
function New-Dugme([string]$Metin, [int]$Genislik) {
    $d = New-Object System.Windows.Forms.Button
    $d.Text = $Metin; $d.Width = $Genislik; $d.Height = 30
    [void]$alt.Controls.Add($d)
    return $d
}
$btnAc = New-Dugme 'Secilenleri Ac' 140
$btnAc.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$btnTum = New-Dugme 'Tumunu Sec' 100
$btnHic = New-Dugme 'Hicbiri' 80
$btnAd = New-Dugme 'Adini Degistir' 120
$btnKaldir = New-Dugme 'Listeden Kaldir' 120
$btnKapat = New-Dugme 'Kapat' 80
$chkKapali = New-Object System.Windows.Forms.CheckBox
$chkKapali.Text = 'Kapatilanlari da goster'; $chkKapali.Width = 170; $chkKapali.Height = 30
[void]$alt.Controls.Add($chkKapali)
$chkAcik = New-Object System.Windows.Forms.CheckBox
$chkAcik.Text = 'Acik olanlari da goster'; $chkAcik.Width = 170; $chkAcik.Height = 30
[void]$alt.Controls.Add($chkAcik)
$chkBas = New-Object System.Windows.Forms.CheckBox
$chkBas.Text = 'Bilgisayar acilinca sor'; $chkBas.Width = 170; $chkBas.Height = 30
$chkBas.Checked = Test-Path -LiteralPath $BasKisayol
[void]$alt.Controls.Add($chkBas)

$form.Controls.Add($lv)
$form.Controls.Add($ust)
$form.Controls.Add($bilgi)
$form.Controls.Add($alt)

function Update-Liste {
    $lv.BeginUpdate()
    $lv.Items.Clear()
    $script:Durumlar = @(Get-Oturumlar)
    $isaretli = @(Get-Isaretliler $script:Durumlar)
    $goster = @($script:Durumlar | Where-Object { $_.Durum -eq 'acilabilir' -or ($chkKapali.Checked -and $_.Durum -eq 'kapali') -or ($chkAcik.Checked -and $_.Durum -eq 'acik') } | Sort-Object Etkinlik -Descending)
    foreach ($o in $goster) {
        $b = Get-Bilgi $o.Kayit
        if ($o.Durum -ne 'acik') { Save-OtoAd $o.Kayit $b }
        $it = New-Object System.Windows.Forms.ListViewItem([string]$b.Baslik)
        [void]$it.SubItems.Add([string]$b.Tur)
        [void]$it.SubItems.Add([string]$b.Yer)
        [void]$it.SubItems.Add([string]$b.Repo)
        [void]$it.SubItems.Add($(if ($o.Durum -eq 'acik') { 'su an acik' } else { Format-Zaman $o.Etkinlik }))
        $it.Tag = [string]$o.Kayit.id
        $it.Name = [string]$o.Durum
        if ($o.Durum -eq 'acik') { $it.ForeColor = [System.Drawing.Color]::FromArgb(26, 127, 55) }
        elseif ($o.Durum -ne 'acilabilir') { $it.ForeColor = [System.Drawing.Color]::Gray }
        $it.Checked = ($isaretli -contains [string]$o.Kayit.id)
        $ipucu = [string]$b.Baslik
        if ($b.Son) { $ipucu += "`r`nSon mesajin: " + $b.Son }
        $it.ToolTipText = $ipucu + "`r`n" + $b.Yer
        [void]$lv.Items.Add($it)
    }
    $lv.EndUpdate()
    $n = @($goster | Where-Object { $_.Durum -eq 'acilabilir' }).Count
    $acik = @($script:Durumlar | Where-Object { $_.Durum -eq 'acik' }).Count
    if ($goster.Count -eq 0) { $bilgi.Text = 'Geri acilacak pencere yok.' } else { $bilgi.Text = ('{0} kapanan konusma.' -f $n) }
    if ($acik -gt 0) { $bilgi.Text += ('  Su an acik: {0} konusma.' -f $acik) }
}
function Get-Secili { return @($lv.Items | Where-Object { $_.Checked -and $_.Name -ne 'acik' } | ForEach-Object { [string]$_.Tag }) }

function Read-YeniAd([string]$Mevcut) {
    $d = New-Object System.Windows.Forms.Form
    $d.Text = 'Konusmanin adi'; $d.ClientSize = New-Object System.Drawing.Size(460, 118)
    $d.StartPosition = 'CenterParent'; $d.FormBorderStyle = 'FixedDialog'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
    $d.Font = $form.Font; $d.TopMost = $form.TopMost
    $e = New-Object System.Windows.Forms.Label; $e.Text = 'Yeni ad (bos birakirsan otomatik ada doner):'; $e.SetBounds(12, 12, 436, 20)
    $t = New-Object System.Windows.Forms.TextBox; $t.SetBounds(12, 36, 436, 24); $t.MaxLength = 80; $t.Text = $Mevcut
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Kaydet'; $ok.DialogResult = 'OK'; $ok.SetBounds(262, 76, 90, 30)
    $ip = New-Object System.Windows.Forms.Button; $ip.Text = 'Vazgec'; $ip.DialogResult = 'Cancel'; $ip.SetBounds(358, 76, 90, 30)
    $d.Controls.AddRange(@($e, $t, $ok, $ip)); $d.AcceptButton = $ok; $d.CancelButton = $ip
    $d.add_Shown({
        $t.Focus(); $t.SelectAll()
        if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') { $t.Text = $env:REPOKURULUM_TEST_AD; $ok.PerformClick() }
    })
    $c = $d.ShowDialog($form)
    $yeni = $t.Text
    $d.Dispose()
    if ($c -ne 'OK') { return $null }
    return $yeni
}
function Edit-SeciliAd {
    $it = $lv.FocusedItem
    if ($lv.SelectedItems.Count -gt 0) { $it = $lv.SelectedItems[0] }
    if (-not $it) { [System.Windows.Forms.MessageBox]::Show('Once adini degistirecegin satira tikla.', 'Son pencereler') | Out-Null; return }
    $yeni = Read-YeniAd ([string]$it.Text)
    if ($null -eq $yeni) { return }
    if (-not (Set-OturumAdi ([string]$it.Tag) $yeni)) { [System.Windows.Forms.MessageBox]::Show('Ad kaydedilemedi.', 'Son pencereler') | Out-Null; return }
    $it.Text = [string](Get-Bilgi (Read-Kayit ([string]$it.Tag))).Baslik
    $it.ToolTipText = $it.Text
}
$btnAd.add_Click({ Edit-SeciliAd })
$lv.add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'F2') { $e.Handled = $true; Edit-SeciliAd } })
$chkAcik.add_CheckedChanged({ Update-Liste })
$btnTum.add_Click({ foreach ($it in $lv.Items) { if ($it.Name -ne 'acik') { $it.Checked = $true } } })
$btnHic.add_Click({ foreach ($it in $lv.Items) { $it.Checked = $false } })
$btnKapat.add_Click({ $form.Close() })
$chkKapali.add_CheckedChanged({ Update-Liste })
$chkBas.add_CheckedChanged({
    $a = Read-Ayar
    Set-Alan $a 'baslangic' ([bool]$chkBas.Checked)
    Save-Ayar $a
    Set-Baslangic ([bool]$chkBas.Checked)
})
$btnKaldir.add_Click({
    $idler = Get-Secili
    if ($idler.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show('Once listeden kaldirilacaklari isaretle.', 'Son pencereler') | Out-Null; return }
    Set-Kaldir $idler
    Update-Liste
})
$btnAc.add_Click({
    $idler = Get-Secili
    if ($idler.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show('Acilacak konusma secilmedi.', 'Son pencereler') | Out-Null; return }
    $form.UseWaitCursor = $true
    Open-Oturumlar $idler
    $form.Close()
})
$form.add_Shown({
    $form.Activate()
    $form.UseWaitCursor = $true
    Update-Liste
    $form.UseWaitCursor = $false
    if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') { 
        if ($env:REPOKURULUM_TEST_AD -and $lv.Items.Count -gt 0) { $lv.Items[0].Selected = $true; $btnAd.PerformClick(); [Console]::Out.WriteLine('OTURUM_AD ' + $lv.Items[0].Tag + ' ' + $lv.Items[0].Text) }
        [Console]::Out.WriteLine('OTURUM_ARAYUZ_OK ' + $lv.Items.Count); $form.Close()
    }
})
$form.add_FormClosed({
    if (-not $script:AcilisModu) { return }
    $simdi = Get-Simdi
    foreach ($o in @($script:Durumlar | Where-Object { $_.Durum -eq 'acilabilir' })) {
        $k = Read-Kayit ([string]$o.Kayit.id)
        if (-not $k -or [long]$k.son -ne [long]$o.Kayit.son) { continue }
        Set-Alan $k 'teklif' $simdi
        Save-Kayit $k
    }
})
[void]$form.ShowDialog()
try { $mx.ReleaseMutex() } catch { }
exit 0
