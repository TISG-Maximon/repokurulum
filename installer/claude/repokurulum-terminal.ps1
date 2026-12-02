# repokurulum
param([switch]$Varsayilan)
$ErrorActionPreference = 'SilentlyContinue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-Kimlik([string]$ad) {
    $md5 = [Security.Cryptography.MD5]::Create()
    $b = $md5.ComputeHash($Utf8.GetBytes('repokurulum-terminal-' + $ad))
    return '{' + (New-Object Guid (, $b)).ToString() + '}'
}

$bin = Join-Path $env:USERPROFILE '.local\bin'
$hesaplar = @('ana')
$kok = Join-Path $env:USERPROFILE '.claude-hesaplar'
if (Test-Path -LiteralPath $kok) { $hesaplar += @(Get-ChildItem -LiteralPath $kok -Directory | ForEach-Object { $_.Name }) }

$ac = Join-Path $bin 'ClaudeAc.bat'
$profiller = @()
$profiller += [ordered]@{ guid = (Get-Kimlik 'claude'); name = 'Claude'; commandline = ('cmd.exe /k "' + $ac + '"'); startingDirectory = '%USERPROFILE%'; tabTitle = 'Claude'; tabColor = '#D97757'; hidden = $false }
$glmAc = Join-Path $env:USERPROFILE '.claude\repokurulum-glm-ac.ps1'
if (Test-Path -LiteralPath $glmAc) {
    $profiller += [ordered]@{ guid = (Get-Kimlik 'glm'); name = 'GLM'; commandline = ('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $glmAc + '"'); startingDirectory = '%USERPROFILE%'; tabTitle = 'GLM'; tabColor = '#2563EB'; hidden = $false }
}
foreach ($h in ($hesaplar | Where-Object { $_ -ne 'glm' })) {
    $profiller += [ordered]@{ guid = (Get-Kimlik ('claude-hesap-' + $h)); name = ('Claude - ' + $h); commandline = ('cmd.exe /k "' + $ac + '" "" "" ' + $h); startingDirectory = '%USERPROFILE%'; tabTitle = ('Claude - ' + $h); hidden = $false }
}
$fragKlasor = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\RepoKurulum'
New-Item -ItemType Directory -Force -Path $fragKlasor | Out-Null
[IO.File]::WriteAllText((Join-Path $fragKlasor 'claude.json'), (@{ profiles = $profiller } | ConvertTo-Json -Depth 5), $Utf8)
Write-Output ("Windows Terminal profilleri yazildi: " + ($profiller.Count) + " profil")

if ($Varsayilan) {
    $kimlik = Get-Kimlik 'claude'
    $ayarlar = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
    )
    $degisti = $false
    foreach ($a in $ayarlar) {
        if (-not (Test-Path -LiteralPath $a)) { continue }
        $metin = [IO.File]::ReadAllText($a)
        if ($metin -match '"defaultProfile"\s*:\s*"[^"]*"') {
            if (-not (Test-Path -LiteralPath ($a + '.repokurulum.bak'))) { Copy-Item -LiteralPath $a -Destination ($a + '.repokurulum.bak') }
            $yeni = [regex]::Replace($metin, '"defaultProfile"\s*:\s*"[^"]*"', ('"defaultProfile": "' + $kimlik + '"'), 1)
            if ($yeni -ne $metin) { [IO.File]::WriteAllText($a, $yeni, $Utf8); $degisti = $true }
            Write-Output ("Varsayilan profil Claude yapildi: " + $a)
        }
    }
    if (-not $degisti) { Write-Output 'Windows Terminal ayar dosyasi bulunamadi; Terminal bir kez acildiktan sonra kurulumu tekrar calistir ya da Ayarlar > Baslangic > Varsayilan profil = Claude sec.' }
}
