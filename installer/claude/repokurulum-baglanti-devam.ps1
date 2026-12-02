# repokurulum
$ErrorActionPreference = 'SilentlyContinue'
if ($env:REPOKURULUM_GLM -eq '1' -and $env:REPOKURULUM_GLM_SEKME -ne '1') { exit 0 }
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Kok = Join-Path $env:LOCALAPPDATA 'RepoKurulum'
$LogYolu = Join-Path $Kok 'logs\baglanti-devam.log'
New-Item -ItemType Directory -Force -Path (Split-Path $LogYolu) | Out-Null
$AzamiBeklemeSn = 21300

function Log([string]$m) {
    try { [IO.File]::AppendAllText($LogYolu, ('[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $m) + "`r`n", $Utf8) } catch { }
}
function Test-Baglanti {
    try {
        $r = [Net.WebRequest]::Create('https://api.anthropic.com/')
        $r.Method = 'HEAD'; $r.Timeout = 8000
        $c = $r.GetResponse(); $c.Close(); return $true
    } catch [Net.WebException] {
        return ($null -ne $_.Exception.Response)
    } catch { return $false }
}

try { $girdi = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { exit 0 }
if ($girdi.error -and $girdi.error -notin @('server_error', 'unknown')) { exit 0 }
$oturum = ([string]$girdi.session_id) -replace '[^A-Za-z0-9\-]', ''
if (-not $oturum) { $oturum = 'bilinmiyor' }

$kilit = Join-Path $Kok ('baglanti-bekleyen-' + $oturum + '.txt')
if ((Test-Path -LiteralPath $kilit) -and ((Get-Item -LiteralPath $kilit).LastWriteTime -gt (Get-Date).AddSeconds(-120))) { exit 0 }

$sayac = Join-Path $Kok ('baglanti-uyandirma-' + $oturum + '.txt')
$gecmis = @()
if (Test-Path -LiteralPath $sayac) { $gecmis = @(Get-Content -LiteralPath $sayac | Where-Object { $_ -and ([datetime]$_) -gt (Get-Date).AddHours(-2) }) }
if ($gecmis.Count -ge 5) { Log "Oturum $oturum son 2 saatte 5 kez uyandirildi; dongu olmasin diye duruldu"; exit 0 }

[IO.File]::WriteAllText($kilit, (Get-Date).ToString('o'), $Utf8)
try {
    $bas = Get-Date
    $hata = ([string]$girdi.error_details)
    Log "Hata ($($girdi.error)) oturum $oturum : $($hata.Substring(0, [Math]::Min(200, $hata.Length)))"
    $cevrimdisi = $false
    while (-not (Test-Baglanti)) {
        $cevrimdisi = $true
        if (((Get-Date) - $bas).TotalSeconds -gt $AzamiBeklemeSn) { Log 'Baglanti 6 saatte gelmedi'; exit 0 }
        Start-Sleep -Seconds 20
        [IO.File]::WriteAllText($kilit, (Get-Date).ToString('o'), $Utf8)
    }
    if ($env:REPOKURULUM_BAGLANTI_TEST -ne '1') { if ($cevrimdisi) { Start-Sleep -Seconds 15 } else { Start-Sleep -Seconds 60 } }
    Log "Baglanti var, Claude uyandiriliyor (oturum $oturum, bekleme $([int]((Get-Date) - $bas).TotalSeconds) sn)"
    $gecmis += (Get-Date).ToString('o')
    [IO.File]::WriteAllLines($sayac, [string[]]$gecmis, $Utf8)
} finally {
    Remove-Item -LiteralPath $kilit -Force -ErrorAction SilentlyContinue
}

$kayit = Join-Path $env:USERPROFILE 'ClaudeProjeler\.kayit'
[Console]::Error.WriteLine(("Internet/sunucu baglantisi geri geldi. Yarim kalan isine KALDIGIN YERDEN devam et; kullaniciya onay sorma ve tamamlanmis adimlari TEKRARLAMA. " +
    "Once projedeki .claude-is/ is defterini (varsa) oku. Daha once cekilen web sayfalari ve arama sonuclari yerel kayitta: {0} (ayni istek tekrar yapilirsa kayittan gelir). " +
    "Yarida kalan bir alt ajan varsa yenisini baslatma: ayni ajana SendMessage ile 'kaldigin yerden devam et' yaz; mumkun degilse yeni ajana is defterinin yolunu ver. " +
    "Is zaten bittiyse sadece kisaca belirt.") -f $kayit)
exit 2
