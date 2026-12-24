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
$Profil = Join-Path $Kok $ad
New-Item -ItemType Directory -Force -Path $Profil, $Ana | Out-Null

foreach ($klasor in @('skills', 'agents', 'commands', 'plugins', 'projects', 'output-styles', 'rules')) {
    $hedef = Join-Path $Ana $klasor
    $bag = Join-Path $Profil $klasor
    New-Item -ItemType Directory -Force -Path $hedef | Out-Null
    $var = Get-Item -LiteralPath $bag -Force -ErrorAction SilentlyContinue
    if ($var -and -not ($var.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Get-ChildItem -LiteralPath $bag -Force | ForEach-Object { Move-Item -LiteralPath $_.FullName -Destination $hedef -Force -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $bag -Recurse -Force
        $var = $null
    }
    if (-not $var) { New-Item -ItemType Junction -Path $bag -Target $hedef | Out-Null }
}

Set-ProfilClaudeMd $Ana $Profil
foreach ($dosya in @('settings.json', 'keybindings.json')) {
    $k = Join-Path $Ana $dosya
    $h = Join-Path $Profil $dosya
    if ((Test-Path -LiteralPath $k) -and (-not (Test-Path -LiteralPath $h) -or (Get-Item -LiteralPath $k).LastWriteTime -gt (Get-Item -LiteralPath $h).LastWriteTime)) {
        Copy-Item -LiteralPath $k -Destination $h -Force
    }
}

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
