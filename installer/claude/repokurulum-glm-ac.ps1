# repokurulum
param(
    [string]$Klasor,
    [string]$Mod,
    [string]$Model,
    [string]$Efor,
    [string]$Oturum,
    [switch]$Kuru,
    [switch]$Modeller
)
$ErrorActionPreference = 'Continue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$AyarKok = Join-Path $env:LOCALAPPDATA 'RepoKurulum'
$AyarDosya = Join-Path $AyarKok 'glm-ayar.json'
$Gecmis = Join-Path $AyarKok 'glm-son-klasorler.txt'
$Profil = Join-Path $env:USERPROFILE '.claude-glm'
$Ana = Join-Path $env:USERPROFILE '.claude'
$Kod = Join-Path $env:USERPROFILE '.local\bin\glm-kod.cmd'
$Yedek = @('glm-5.4', 'glm-5.3', 'glm-5.3-flash', 'glm-4.7')
New-Item -ItemType Directory -Force -Path $AyarKok | Out-Null
try { $Host.UI.RawUI.WindowTitle = 'GLM' } catch { }

function Read-Ayar {
    $a = [ordered]@{ model = ''; efor = 'medium'; modeller = @(); bilinen = @(); kontrol = '' }
    if (Test-Path -LiteralPath $AyarDosya) {
        try {
            $j = [IO.File]::ReadAllText($AyarDosya) | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) { $a[$p.Name] = $p.Value }
        } catch { }
    }
    foreach ($ad in 'modeller', 'bilinen') { $a[$ad] = @(@($a[$ad]) | Where-Object { $_ } | ForEach-Object { [string]$_ } | Where-Object { $_.Trim() }) }
    return $a
}
function Save-Ayar($a) { [IO.File]::WriteAllText($AyarDosya, ($a | ConvertTo-Json -Depth 5), $Utf8) }
function Get-Anahtar {
    $k = $env:ZAI_API_KEY
    if (-not $k) { $k = [Environment]::GetEnvironmentVariable('ZAI_API_KEY', 'User') }
    return $k
}
function Get-Surum([string]$m) {
    $s = [regex]::Match($m, '(\d+(\.\d+)*)').Groups[1].Value
    try { return [version]($s + $(if ($s -notmatch '\.') { '.0' } else { '' })) } catch { return [version]'0.0' }
}
function Get-ModelListesi($a, [bool]$Zorla) {
    if (-not $Zorla -and $a.kontrol -and ([datetime]$a.kontrol) -gt (Get-Date).AddHours(-24) -and @($a.modeller).Count -gt 0) { return @($a.modeller) }
    $k = Get-Anahtar
    $liste = @()
    if ($k) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
            $r = Invoke-RestMethod -Uri 'https://api.z.ai/api/paas/v4/models' -Headers @{ Authorization = "Bearer $k" } -TimeoutSec 20
            $liste = @($r.data | ForEach-Object { [string]$_.id } | Where-Object { $_ -match '^glm' })
        } catch { }
        if ($liste.Count -eq 0) {
            try {
                $r = Invoke-RestMethod -Uri 'https://api.z.ai/api/anthropic/v1/models' -Headers @{ 'x-api-key' = $k; 'anthropic-version' = '2023-06-01' } -TimeoutSec 20
                $liste = @($r.data | ForEach-Object { [string]$_.id } | Where-Object { $_ -match '^glm' })
            } catch { }
        }
    }
    if ($liste.Count -eq 0) {
        if (@($a.modeller).Count -gt 0) { return @($a.modeller) }
        return $Yedek
    }
    $liste = @($liste | Where-Object { $_ -notmatch '(?i)v$|vision|image|audio|tts|asr|embed|video|ocr|\dv\b|-v\d' } | Sort-Object -Unique)
    $liste = @($liste | Sort-Object @{ Expression = { Get-Surum $_ }; Descending = $true }, @{ Expression = { $_ -match 'flash|air|lite' } }, @{ Expression = { $_ } })
    $a.modeller = $liste
    $a.kontrol = (Get-Date).ToString('o')
    return $liste
}
function Read-Secim([string]$Soru, [int]$Adet, [string]$Varsayilan) {
    $c = Read-Host $Soru
    if (-not $c) { return $Varsayilan }
    return $c.Trim()
}

$a = Read-Ayar
if ($Oturum -and @($a.modeller).Count -gt 0) { $liste = @($a.modeller) } else { $liste = Get-ModelListesi $a ([bool]$Modeller) }
$yeni = @($liste | Where-Object { @($a.bilinen) -notcontains $_ })
if (@($a.bilinen).Count -eq 0) { $yeni = @() }
$a.bilinen = @(@($a.bilinen) + $liste | Sort-Object -Unique)
Save-Ayar $a
if ($Modeller) { $liste; exit 0 }

Write-Host ''
Write-Host '  ===================  GLM  ===================' -ForegroundColor Cyan
if ($yeni.Count -gt 0) { Write-Host ('  YENI GLM MODELI: ' + ($yeni -join ', ')) -ForegroundColor Yellow }
if (-not (Test-Path -LiteralPath $Kod)) { Write-Host '  [HATA] GLM kurulu degil: Repo Kurulum > GLM sekmesi > "GLM kod ajanlari"' -ForegroundColor Red; exit 1 }
if (-not (Get-Anahtar)) { Write-Host '  [HATA] ZAI_API_KEY yok: Repo Kurulum > GLM sekmesinden anahtari gir' -ForegroundColor Red; exit 1 }

$varsayilanModel = if ($a.model -and $liste -contains $a.model) { $a.model } else { $liste[0] }
if (-not $Model) {
    Write-Host ''
    Write-Host '  Model:'
    for ($i = 0; $i -lt $liste.Count; $i++) {
        $isaret = if ($liste[$i] -eq $varsayilanModel) { '  <- son kullanilan' } elseif ($yeni -contains $liste[$i]) { '  (YENI)' } else { '' }
        Write-Host ('    [{0}] {1}{2}' -f ($i + 1), $liste[$i], $isaret)
    }
    $c = Read-Secim ("  Secim [Enter = $varsayilanModel]") $liste.Count ''
    $Model = $varsayilanModel
    if ($c -match '^\d+$' -and [int]$c -ge 1 -and [int]$c -le $liste.Count) { $Model = $liste[[int]$c - 1] } elseif ($c) { $Model = $c }
}
$eforlar = @('low', 'medium', 'high')
$eforAd = @{ low = 'dusuk'; medium = 'orta'; high = 'yuksek' }
if (-not $Efor) {
    $ve = if ($eforlar -contains $a.efor) { $a.efor } else { 'medium' }
    Write-Host ''
    Write-Host '  Efor (dusunme derinligi):  [1] dusuk   [2] orta   [3] yuksek'
    $c = Read-Secim ("  Secim [Enter = " + $eforAd[$ve] + "]") 3 ''
    $Efor = $ve
    if ($c -match '^[1-3]$') { $Efor = $eforlar[[int]$c - 1] }
}
$a.model = $Model; $a.efor = $Efor
Save-Ayar $a

if (-not $Klasor) {
    $son = @()
    if (Test-Path -LiteralPath $Gecmis) { $son = @(Get-Content -LiteralPath $Gecmis -Encoding UTF8 | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 9) }
    Write-Host ''
    Write-Host '  GLM hangi klasorde acilsin?'
    for ($i = 0; $i -lt $son.Count; $i++) { Write-Host ('    [{0}] {1}' -f ($i + 1), $son[$i]) }
    Write-Host '    [S] Klasor sec (pencere acilir)'
    Write-Host ('    [K] Kullanici klasorum: ' + $env:USERPROFILE)
    $c = Read-Secim '  Secim' 0 ''
    if ($c -match '^\d+$' -and [int]$c -ge 1 -and [int]$c -le $son.Count) { $Klasor = $son[[int]$c - 1] }
    elseif ($c -match '^[kK]$') { $Klasor = $env:USERPROFILE }
    elseif ($c -match '^[sS]$' -or -not $c) {
        if (-not $c -and $son.Count -gt 0) { $Klasor = $son[0] } else {
            Add-Type -AssemblyName System.Windows.Forms
            $f = New-Object System.Windows.Forms.Form; $f.TopMost = $true
            $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'GLM hangi klasorde calissin?'
            if ($d.ShowDialog($f) -eq 'OK') { $Klasor = $d.SelectedPath }
        }
    }
}
if (-not $Klasor -or -not (Test-Path -LiteralPath $Klasor)) { Write-Host '  Klasor secilmedi.'; exit 1 }
$yeniListe = @($Klasor) + @(if (Test-Path -LiteralPath $Gecmis) { Get-Content -LiteralPath $Gecmis -Encoding UTF8 | Where-Object { $_ -and $_ -ne $Klasor } }) | Select-Object -First 9
[IO.File]::WriteAllLines($Gecmis, [string[]]$yeniListe, $Utf8)

if ($Oturum) { $Mod = 'oturum' }
if (-not $Mod) {
    Write-Host ''
    Write-Host '    [1] Yeni konusma   [2] Bu klasordeki son konusmaya devam   [3] Eski konusmalardan sec'
    $c = Read-Secim '  Secim [Enter = yeni]' 3 '1'
    $Mod = @{ '1' = 'yeni'; '2' = 'devam'; '3' = 'sec' }[$c]
    if (-not $Mod) { $Mod = 'yeni' }
}
$bayrak = @()
if ($Mod -eq 'oturum') { $bayrak = @('--resume', $Oturum) } elseif ($Mod -eq 'devam') { $bayrak = @('--continue') } elseif ($Mod -eq 'sec') { $bayrak = @('--resume') }

function Set-ProfilClaudeMd([string]$Ana, [string]$Profil) {
    $k = Join-Path $Ana 'CLAUDE.md'; $h = Join-Path $Profil 'CLAUDE.md'
    $bag = '@~/.claude/CLAUDE.md'
    $u = New-Object System.Text.UTF8Encoding($false)
    $ust = "<!-- repokurulum: bu profil ana ~/.claude/CLAUDE.md dosyasini kullanir (asagidaki satir); buraya eklenenler yalniz bu profilde kalir -->`n$bag`n"
    if (-not (Test-Path -LiteralPath $h)) { [IO.File]::WriteAllText($h, $ust, $u); return }
    $mevcut = [IO.File]::ReadAllText($h, $u)
    if ($mevcut.Contains($bag)) { return }
    if ((Test-Path -LiteralPath $k) -and $mevcut -ceq [IO.File]::ReadAllText($k, $u)) { [IO.File]::WriteAllText($h, $ust, $u); return }
    [IO.File]::WriteAllText($h, $ust + "`n" + $mevcut, $u)
}
New-Item -ItemType Directory -Force -Path $Profil, $Ana | Out-Null
foreach ($k in @('skills', 'agents', 'commands', 'plugins', 'output-styles', 'rules')) {
    $hedef = Join-Path $Ana $k; $bag = Join-Path $Profil $k
    New-Item -ItemType Directory -Force -Path $hedef | Out-Null
    if (-not (Test-Path -LiteralPath $bag)) { New-Item -ItemType Junction -Path $bag -Target $hedef | Out-Null }
}
$anaAyar = Join-Path $Ana 'settings.json'
$glmAyar = Join-Path $Profil 'settings.json'
$s = $null
if (Test-Path -LiteralPath $glmAyar) { try { $s = [IO.File]::ReadAllText($glmAyar) | ConvertFrom-Json } catch { $s = $null } }
if (-not $s -and (Test-Path -LiteralPath $anaAyar)) { try { $s = [IO.File]::ReadAllText($anaAyar) | ConvertFrom-Json } catch { $s = $null } }
if (-not $s) { $s = New-Object PSObject }
foreach ($alan in @('model')) { if ($s.PSObject.Properties[$alan]) { $s.PSObject.Properties.Remove($alan) } }
if ((Test-Path -LiteralPath $anaAyar)) {
    try {
        $ana = [IO.File]::ReadAllText($anaAyar) | ConvertFrom-Json
        foreach ($alan in @('hooks', 'statusLine', 'enabledPlugins', 'extraKnownMarketplaces')) {
            if ($ana.PSObject.Properties[$alan]) { $s | Add-Member -NotePropertyName $alan -NotePropertyValue $ana.$alan -Force }
        }
    } catch { }
}
$s | Add-Member -NotePropertyName effortLevel -NotePropertyValue $Efor -Force
if (-not $s.PSObject.Properties['permissions']) { $s | Add-Member -NotePropertyName permissions -NotePropertyValue (New-Object PSObject) }
$deny = @(); if ($s.permissions.PSObject.Properties['deny']) { $deny = @($s.permissions.deny) }
if ($deny -notcontains 'WebSearch') { $deny += 'WebSearch' }
$s.permissions | Add-Member -NotePropertyName deny -NotePropertyValue $deny -Force
$repoDizin = @()
$repoDosya = Join-Path $env:LOCALAPPDATA 'RepoKurulum\repolarim.json'
if (Test-Path -LiteralPath $repoDosya) { try { $rv = [IO.File]::ReadAllText($repoDosya) | ConvertFrom-Json; $repoDizin = @($rv.repolar | Where-Object { $_.glm -and (Test-Path -LiteralPath $_.klasor) } | ForEach-Object { [string]$_.klasor }) } catch { } }
$s.permissions | Add-Member -NotePropertyName additionalDirectories -NotePropertyValue $repoDizin -Force
[IO.File]::WriteAllText($glmAyar, ($s | ConvertTo-Json -Depth 32), $Utf8)
Set-ProfilClaudeMd $Ana $Profil
foreach ($dosya in @('keybindings.json')) {
    $k = Join-Path $Ana $dosya; $h = Join-Path $Profil $dosya
    if ((Test-Path -LiteralPath $k) -and (-not (Test-Path -LiteralPath $h) -or (Get-Item -LiteralPath $k).LastWriteTime -gt (Get-Item -LiteralPath $h).LastWriteTime)) { Copy-Item -LiteralPath $k -Destination $h -Force }
}
$anaJson = Join-Path $env:USERPROFILE '.claude.json'
$glmJson = Join-Path $Profil '.claude.json'
if (Test-Path -LiteralPath $anaJson) {
    try {
        $aj = [IO.File]::ReadAllText($anaJson) | ConvertFrom-Json
        if ($aj.mcpServers) {
            $gj = if (Test-Path -LiteralPath $glmJson) { [IO.File]::ReadAllText($glmJson) | ConvertFrom-Json } else { New-Object PSObject }
            $gj | Add-Member -NotePropertyName mcpServers -NotePropertyValue $aj.mcpServers -Force
            [IO.File]::WriteAllText($glmJson, ($gj | ConvertTo-Json -Depth 64), $Utf8)
        }
    } catch { }
}

$env:CLAUDE_CONFIG_DIR = $Profil
$env:GLM_MODEL = $Model
$env:REPOKURULUM_GLM_EFOR = $Efor
$env:REPOKURULUM_GLM_SEKME = '1'
Set-Location -LiteralPath $Klasor
try { $Host.UI.RawUI.WindowTitle = "GLM - $Model - $Klasor" } catch { }
Write-Host ''
Write-Host ("  Model : $Model   Efor: " + $eforAd[$Efor])
Write-Host "  Klasor: $Klasor"
Write-Host '  Yeni GLM sekmesi: Ctrl+Shift+D (bu sekmeyi cogaltir)   Cikis: /exit'
Write-Host ''
if ($Kuru -or $env:CLAUDEAC_KURU -eq '1') { Write-Output ("KURU CALISMA: glm-kod " + ($bayrak -join ' ') + " MODEL=$Model EFOR=$Efor CLAUDE_CONFIG_DIR=$Profil"); exit 0 }
& $Kod @bayrak
