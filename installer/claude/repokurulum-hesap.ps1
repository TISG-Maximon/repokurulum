# repokurulum
param(
    [string]$Ad,
    [switch]$Liste
)
$ErrorActionPreference = 'Stop'
$Ana = Join-Path $env:USERPROFILE '.claude'
$Kok = Join-Path $env:USERPROFILE '.claude-hesaplar'

function Get-DuzAd([string]$s) {
    $t = $s.Trim().ToLower()
    $t = $t.Replace([string][char]0x00E7, 'c').Replace([string][char]0x011F, 'g').Replace([string][char]0x0131, 'i').Replace([string][char]0x00F6, 'o').Replace([string][char]0x015F, 's').Replace([string][char]0x00FC, 'u').Replace([string][char]0x0130, 'i').Replace('i' + [string][char]0x0307, 'i')
    return (($t -replace '[^a-z0-9_-]+', '-').Trim('-'))
}

if ($Liste) {
    'ana'
    $adlar = @()
    if (Test-Path -LiteralPath $Kok) { $adlar = @(Get-ChildItem -LiteralPath $Kok -Directory | ForEach-Object { $_.Name }) }
    $adlar
    exit 0
}

$ad = Get-DuzAd $Ad
if (-not $ad) { [Console]::Error.WriteLine('Hesap adi bos.'); exit 1 }
if ($ad -eq 'ana') { exit 0 }
if ($ad -eq 'gecis') { [Console]::Error.WriteLine("'gecis' ayar komutudur, hesap adi olamaz."); exit 1 }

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
function Merge-Klasor([string]$Kaynak, [string]$Hedef) {
    New-Item -ItemType Directory -Force -Path $Hedef | Out-Null
    foreach ($o in @(Get-ChildItem -LiteralPath $Kaynak -Force)) {
        $h = Join-Path $Hedef $o.Name
        try {
            if (-not (Test-Path -LiteralPath $h)) { Move-Item -LiteralPath $o.FullName -Destination $h -ErrorAction Stop; continue }
            if ($o.PSIsContainer) { Merge-Klasor $o.FullName $h; continue }
            if ($o.LastWriteTime -gt (Get-Item -LiteralPath $h -Force).LastWriteTime) { Copy-Item -LiteralPath $o.FullName -Destination $h -Force -ErrorAction Stop }
            Remove-Item -LiteralPath $o.FullName -Force -ErrorAction Stop
        } catch { [Console]::Error.WriteLine("Tasinamadi (kullanimda olabilir): $($o.FullName)") }
    }
    if (@(Get-ChildItem -LiteralPath $Kaynak -Force).Count -eq 0) { Remove-Item -LiteralPath $Kaynak -Force -ErrorAction SilentlyContinue }
}
$Profil = Join-Path $Kok $ad
New-Item -ItemType Directory -Force -Path $Profil, $Ana | Out-Null

foreach ($klasor in @('skills', 'agents', 'commands', 'plugins', 'projects', 'output-styles', 'rules', 'tasks', 'file-history', 'plans')) {
    $hedef = Join-Path $Ana $klasor
    $bag = Join-Path $Profil $klasor
    New-Item -ItemType Directory -Force -Path $hedef | Out-Null
    $var = Get-Item -LiteralPath $bag -Force -ErrorAction SilentlyContinue
    if ($var -and -not ($var.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Merge-Klasor $bag $hedef
        $var = Get-Item -LiteralPath $bag -Force -ErrorAction SilentlyContinue
    }
    if (-not $var) { New-Item -ItemType Junction -Path $bag -Target $hedef | Out-Null }
}

$profilOnce = $null; try { $profilOnce = [IO.File]::ReadAllText((Join-Path $Profil 'settings.json')) | ConvertFrom-Json } catch { }
Set-ProfilClaudeMd $Ana $Profil
foreach ($dosya in @('settings.json', 'keybindings.json')) {
    $k = Join-Path $Ana $dosya
    $h = Join-Path $Profil $dosya
    if ((Test-Path -LiteralPath $k) -and (-not (Test-Path -LiteralPath $h) -or (Get-Item -LiteralPath $k).LastWriteTime -gt (Get-Item -LiteralPath $h).LastWriteTime)) {
        Copy-Item -LiteralPath $k -Destination $h -Force
    }
}

try {
    $aAyar = Join-Path $Ana 'settings.json'; $pAyar = Join-Path $Profil 'settings.json'
    if ((Test-Path -LiteralPath $aAyar) -and (Test-Path -LiteralPath $pAyar)) {
        $as = [IO.File]::ReadAllText($aAyar) | ConvertFrom-Json; $eskiMetin = [IO.File]::ReadAllText($pAyar); $ps = $eskiMetin | ConvertFrom-Json
        if ($as.PSObject.Properties['statusLine']) { $ps | Add-Member -NotePropertyName statusLine -NotePropertyValue $as.statusLine -Force }
        foreach ($alan in @('enabledPlugins', 'extraKnownMarketplaces')) {
            $b = New-Object PSObject
            foreach ($kay in @($as, $profilOnce)) { if ($kay -and $kay.$alan) { foreach ($o in @($kay.$alan.PSObject.Properties)) { $b | Add-Member -NotePropertyName $o.Name -NotePropertyValue $o.Value -Force } } }
            if (@($b.PSObject.Properties).Count) { $ps | Add-Member -NotePropertyName $alan -NotePropertyValue $b -Force }
        }
        $kancalar = New-Object PSObject
        $olaylar = @(); foreach ($kay in @($as, $profilOnce)) { if ($kay -and $kay.hooks) { $olaylar += @($kay.hooks.PSObject.Properties | ForEach-Object { $_.Name }) } }
        foreach ($olay in @($olaylar | Select-Object -Unique)) {
            $anaG = @($as.hooks.$olay | Where-Object { $_ }); $anaM = @($anaG | ForEach-Object { $_ | ConvertTo-Json -Depth 16 -Compress })
            $ozG = @(); if ($profilOnce) { $ozG = @($profilOnce.hooks.$olay | Where-Object { $_ } | Where-Object { $m = $_ | ConvertTo-Json -Depth 16 -Compress; $m -notmatch 'repokurulum' -and $anaM -notcontains $m }) }
            $hep = [object[]]@($ozG + $anaG)
            if ($hep.Count) { $kancalar | Add-Member -NotePropertyName $olay -NotePropertyValue $hep -Force }
        }
        if (@($kancalar.PSObject.Properties).Count) { $ps | Add-Member -NotePropertyName hooks -NotePropertyValue $kancalar -Force }
        $yeniMetin = $ps | ConvertTo-Json -Depth 32
        if ($yeniMetin -cne $eskiMetin) { $zaman = (Get-Item -LiteralPath $pAyar).LastWriteTime; [IO.File]::WriteAllText($pAyar, $yeniMetin, (New-Object System.Text.UTF8Encoding($false))); (Get-Item -LiteralPath $pAyar).LastWriteTime = $zaman }
    }
} catch { [Console]::Error.WriteLine("Ayarlar aktarilamadi: $($_.Exception.Message)") }

$anaJson = Join-Path $env:USERPROFILE '.claude.json'
$profilJson = Join-Path $Profil '.claude.json'
if (Test-Path -LiteralPath $anaJson) {
    try {
        $a = Get-Content -LiteralPath $anaJson -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($a.mcpServers) {
            if (Test-Path -LiteralPath $profilJson) { $p = Get-Content -LiteralPath $profilJson -Raw -Encoding UTF8 | ConvertFrom-Json } else { $p = New-Object PSObject }
            $p | Add-Member -NotePropertyName mcpServers -NotePropertyValue $a.mcpServers -Force
            $utf8 = New-Object System.Text.UTF8Encoding($false)
            [IO.File]::WriteAllText($profilJson, ($p | ConvertTo-Json -Depth 64), $utf8)
        }
    } catch {
        [Console]::Error.WriteLine("MCP ayarlari kopyalanamadi: $($_.Exception.Message)")
    }
}

$terminal = Join-Path $Ana 'repokurulum-terminal.ps1'
if ((Test-Path -LiteralPath $terminal) -and -not (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA ('Microsoft\Windows Terminal\Fragments\RepoKurulum\.' + $ad)))) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $terminal | Out-Null
    New-Item -ItemType File -Force -Path (Join-Path $env:LOCALAPPDATA ('Microsoft\Windows Terminal\Fragments\RepoKurulum\.' + $ad)) | Out-Null
}
Write-Output $Profil
