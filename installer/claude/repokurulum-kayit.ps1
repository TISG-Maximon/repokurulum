# repokurulum
param([string]$Mod = 'Son')
$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::InputEncoding = [Text.Encoding]::UTF8; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Kok = Join-Path $env:USERPROFILE 'ClaudeProjeler\.kayit'
$Onbellek = Join-Path $Kok 'onbellek'
$Gun = 7
if ($env:REPOKURULUM_KAYIT_GUN) { $Gun = [int]$env:REPOKURULUM_KAYIT_GUN }

try { $g = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { exit 0 }
$arac = [string]$g.tool_name
if (-not $arac) { exit 0 }

function Get-Anahtar($ad, $girdi) {
    if ($ad -eq 'WebFetch') { return 'WebFetch|' + ([string]$girdi.url).Trim().TrimEnd('/') }
    if ($ad -eq 'WebSearch') { return 'WebSearch|' + ([string]$girdi.query).Trim().ToLower() }
    $alanlar = @($girdi.PSObject.Properties | Sort-Object Name | ForEach-Object { $_.Name + '=' + ($_.Value | ConvertTo-Json -Compress -Depth 8) })
    return $ad + '|' + ($alanlar -join '&')
}
function Get-Ozet([string]$s) {
    $sha = [Security.Cryptography.SHA1]::Create()
    return (($sha.ComputeHash($Utf8.GetBytes($s)) | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 20)
}
function Test-Onbelleklenir($ad) {
    if ($ad -in @('WebFetch', 'WebSearch')) { return $true }
    return ($ad -match '^mcp__' -and $ad -match '(?i)search|fetch|scrape|crawl|extract|read_url|get-library-docs|query-docs|resolve-library|convert_to_markdown|repomix|pack_remote')
}
$girdiJson = $g.tool_input | ConvertTo-Json -Compress -Depth 8
$yenile = $girdiJson -match '\[yenile\]'

if ($Mod -eq 'On') {
    if (-not (Test-Onbelleklenir $arac) -or $yenile) { exit 0 }
    $dosya = Join-Path $Onbellek ((Get-Ozet (Get-Anahtar $arac $g.tool_input)) + '.md')
    if (-not (Test-Path -LiteralPath $dosya)) { exit 0 }
    $yas = (Get-Date) - (Get-Item -LiteralPath $dosya).LastWriteTime
    if ($yas.TotalDays -gt $Gun) { exit 0 }
    $neden = "Bu istek daha once yapildi ve sonucu yerel kayitta var ($([int]$yas.TotalHours) saat once): $dosya  -  Interneti ve tokeni bosa harcamamak icin bu dosyayi Read ile oku. Kayit yetersiz ya da eskiyse ayni istegi, girdisine [yenile] ekleyerek tekrar yap."
    $cikti = @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'deny'; permissionDecisionReason = $neden } }
    [Console]::Out.Write(($cikti | ConvertTo-Json -Compress -Depth 4))
    exit 0
}

$proje = 'genel'
if ($g.cwd) { $proje = (Split-Path ([string]$g.cwd) -Leaf) -replace '[^\w\-]+', '-' }
$defterKlasor = Join-Path $Kok ('defter\' + $proje)
New-Item -ItemType Directory -Force -Path $Onbellek, $defterKlasor | Out-Null
$yanit = $g.tool_response
if ($yanit -isnot [string]) { $yanit = $yanit | ConvertTo-Json -Depth 12 }
$zaman = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$ajan = ''
if ($g.agent_type) { $ajan = " [ajan: $($g.agent_type)]" }

$hedefDosya = ''
if ((Test-Onbelleklenir $arac) -and $yanit -and $yanit.Length -gt 20) {
    $hedefDosya = Join-Path $Onbellek ((Get-Ozet (Get-Anahtar $arac $g.tool_input)) + '.md')
    $ust = "<!-- kayit: $zaman | arac: $arac | girdi: $girdiJson -->`r`n"
    [IO.File]::WriteAllText($hedefDosya, $ust + $yanit, $Utf8)
} elseif ($arac -in @('Agent', 'Task') -and $yanit) {
    $hedefDosya = Join-Path $defterKlasor ('ajan-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.md')
    $istem = [string]$g.tool_input.prompt
    [IO.File]::WriteAllText($hedefDosya, "# Ajan: $($g.tool_input.subagent_type) - $zaman`r`n`r`n## Gorev`r`n$istem`r`n`r`n## Sonuc`r`n$yanit", $Utf8)
} else { exit 0 }

$kisa = $girdiJson
if ($kisa.Length -gt 220) { $kisa = $kisa.Substring(0, 220) + '...' }
$satir = "- $zaman$ajan **$arac** $kisa -> $hedefDosya`r`n"
$defter = Join-Path $defterKlasor ((Get-Date -Format 'yyyy-MM-dd') + '.md')
for ($i = 0; $i -lt 5; $i++) {
    try { [IO.File]::AppendAllText($defter, $satir, $Utf8); break } catch { Start-Sleep -Milliseconds 150 }
}
exit 0
