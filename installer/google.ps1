# repokurulum
$GoogleDosyaAdi = 'repokurulum-anahtarlar.rka'
$GoogleDurumYolu = Join-Path $env:LOCALAPPDATA 'RepoKurulum\google.json'
$GoogleKapsam = 'openid email https://www.googleapis.com/auth/drive.appdata'

function Get-GoogleUclar {
    $t = $env:REPOKURULUM_GOOGLE_TEST_URL
    if ($t -and $t -notmatch '^http://(127\.0\.0\.1|localhost):\d{2,5}/?$') { $t = $null }
    if ($t) {
        $t = $t.TrimEnd('/')
        return @{ Yetki = "$t/auth"; Token = "$t/token"; Drive = "$t/drive/v3"; Yukle = "$t/upload/drive/v3" }
    }
    return @{ Yetki = 'https://accounts.google.com/o/oauth2/v2/auth'; Token = 'https://oauth2.googleapis.com/token'; Drive = 'https://www.googleapis.com/drive/v3'; Yukle = 'https://www.googleapis.com/upload/drive/v3' }
}
function Get-GoogleIstemci {
    $yol = $null
    if ((Get-GoogleUclar).Token -like 'http://*') { $yol = $env:REPOKURULUM_GOOGLE_ISTEMCI }
    if (-not $yol) { $yol = Join-Path $PSScriptRoot 'google-istemci.json' }
    if (-not (Test-Path -LiteralPath $yol)) { return $null }
    try { $j = [IO.File]::ReadAllText($yol) | ConvertFrom-Json } catch { return $null }
    if ($j.installed) { $j = $j.installed }
    if (-not $j.client_id) { return $null }
    return [pscustomobject]@{ Kimlik = [string]$j.client_id; Gizli = [string]$j.client_secret }
}
function ConvertTo-B64Url([byte[]]$b) { return [Convert]::ToBase64String($b).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
function ConvertFrom-B64Url([string]$s) {
    $s = $s.Replace('-', '+').Replace('_', '/')
    switch ($s.Length % 4) { 2 { $s += '==' } 3 { $s += '=' } }
    return [Convert]::FromBase64String($s)
}
function Protect-Yerel([string]$Metin) {
    $b = [Text.Encoding]::UTF8.GetBytes($Metin)
    if ($env:OS -eq 'Windows_NT') {
        Add-Type -AssemblyName System.Security
        return 'dpapi:' + [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect($b, $null, 'CurrentUser'))
    }
    return 'acik:' + [Convert]::ToBase64String($b)
}
function Unprotect-Yerel([string]$Deger) {
    if ($Deger -like 'dpapi:*') {
        Add-Type -AssemblyName System.Security
        $b = [Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String($Deger.Substring(6)), $null, 'CurrentUser')
        return [Text.Encoding]::UTF8.GetString($b)
    }
    if ($Deger -like 'acik:*') { return [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Deger.Substring(5))) }
    return $null
}
function Read-GoogleDurum {
    if (-not (Test-Path -LiteralPath $GoogleDurumYolu)) { return $null }
    try { return ([IO.File]::ReadAllText($GoogleDurumYolu) | ConvertFrom-Json) } catch { return $null }
}
function Save-GoogleDurum($Durum) {
    New-Item -ItemType Directory -Force -Path (Split-Path $GoogleDurumYolu) | Out-Null
    [IO.File]::WriteAllText($GoogleDurumYolu, ($Durum | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
}
function Connect-Google([string]$Eposta) {
    $ist = Get-GoogleIstemci
    if (-not $ist) { throw 'Google baglantisi henuz ayarlanmamis (installer\google-istemci.json yok). Ayrinti: docs\GOOGLE-KURULUM.md' }
    $u = Get-GoogleUclar
    $dinle = New-Object System.Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
    $dinle.Start()
    try {
        $yonlendir = 'http://127.0.0.1:' + $dinle.LocalEndpoint.Port
        $dogrulayici = ConvertTo-B64Url (Get-Rastgele 48)
        $sha = [Security.Cryptography.SHA256]::Create()
        $meydan = ConvertTo-B64Url ($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($dogrulayici)))
        $sha.Dispose()
        $durum = ConvertTo-B64Url (Get-Rastgele 16)
        $q = [ordered]@{ client_id = $ist.Kimlik; redirect_uri = $yonlendir; response_type = 'code'; scope = $GoogleKapsam; code_challenge = $meydan; code_challenge_method = 'S256'; state = $durum; access_type = 'offline'; prompt = 'consent select_account' }
        if ($Eposta) { $q['login_hint'] = $Eposta }
        $url = $u.Yetki + '?' + ((@($q.Keys) | ForEach-Object { $_ + '=' + [Uri]::EscapeDataString([string]$q[$_]) }) -join '&')
        if ($env:REPOKURULUM_GOOGLE_TARAYICI -eq 'yok') { [Console]::WriteLine('GOOGLE_YETKI_URL ' + $url) } else { Start-Process $url }
        $kod = $null
        $sure = [Diagnostics.Stopwatch]::StartNew()
        while (-not $kod -and $sure.Elapsed.TotalSeconds -lt 300) {
            if (-not $dinle.Pending()) {
                if ($script:UiPompa) { & $script:UiPompa }
                Start-Sleep -Milliseconds 150
                continue
            }
            $istemci = $dinle.AcceptTcpClient()
            $istemci.ReceiveTimeout = 5000; $istemci.SendTimeout = 5000
            $akis = $istemci.GetStream()
            $akis.ReadTimeout = 5000
            $okuyucu = New-Object IO.StreamReader($akis)
            $ilk = ''
            try {
                $ilk = [string]$okuyucu.ReadLine()
                $n = 0
                while ($n -lt 100) { $s = $okuyucu.ReadLine(); $n++; if ($null -eq $s -or $s -eq '') { break } }
            } catch { $istemci.Close(); continue }
            $p = @{}
            $parca = ($ilk -split ' ')
            if ($parca.Count -gt 1 -and $parca[1] -match '\?(.*)$') {
                foreach ($par in ($Matches[1] -split '&')) {
                    $kv = $par -split '=', 2
                    if ($kv.Count -eq 2) { $p[$kv[0]] = [Uri]::UnescapeDataString($kv[1].Replace('+', ' ')) }
                }
            }
            $durumTutar = ([string]$p['state'] -ceq $durum)
            $mesaj = 'Repo Kurulum: Google girisi tamamlandi. Bu sekmeyi kapatabilirsin.'
            if ($durumTutar -and $p['error']) { $mesaj = 'Repo Kurulum: Google girisi yapilmadi. Pencereye donup tekrar deneyebilirsin.' }
            elseif (-not $durumTutar) { $mesaj = 'Repo Kurulum: bu istek tanimadigim bir girise ait.' }
            $govde = [Text.Encoding]::UTF8.GetBytes("<html><head><meta charset='utf-8'></head><body style='font-family:sans-serif;padding:40px'><h2>$mesaj</h2></body></html>")
            $bas = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nContent-Length: $($govde.Length)`r`nConnection: close`r`n`r`n")
            $akis.Write($bas, 0, $bas.Length); $akis.Write($govde, 0, $govde.Length); $akis.Flush()
            $istemci.Close()
            if ($durumTutar -and $p['error']) { throw ('Google girisi yapilmadi: ' + ([string]$p['error'] -replace '[^A-Za-z0-9_]', '')) }
            if ($durumTutar -and $p['code']) { $kod = $p['code'] }
        }
    } finally { $dinle.Stop() }
    if (-not $kod) { throw 'Google girisi 5 dakika icinde tamamlanmadi.' }
    $t = Invoke-RestMethod -Method Post -Uri $u.Token -TimeoutSec 30 -Body @{ code = $kod; client_id = $ist.Kimlik; client_secret = $ist.Gizli; redirect_uri = $yonlendir; grant_type = 'authorization_code'; code_verifier = $dogrulayici }
    if (-not $t.refresh_token) { throw 'Google yenileme anahtari vermedi; tekrar dene.' }
    $adres = ''
    if ($t.id_token) { $adres = [string](([Text.Encoding]::UTF8.GetString((ConvertFrom-B64Url (($t.id_token -split '\.')[1])))) | ConvertFrom-Json).email }
    return [pscustomobject]@{ Eposta = $adres; Yenileme = [string]$t.refresh_token; Erisim = [string]$t.access_token }
}
function Get-GoogleErisim([string]$Yenileme) {
    $ist = Get-GoogleIstemci
    if (-not $ist) { throw 'Google baglantisi ayarlanmamis (installer\google-istemci.json yok).' }
    $u = Get-GoogleUclar
    try {
        $t = Invoke-RestMethod -Method Post -Uri $u.Token -TimeoutSec 30 -Body @{ refresh_token = $Yenileme; client_id = $ist.Kimlik; client_secret = $ist.Gizli; grant_type = 'refresh_token' }
    } catch {
        if ([string]$_ -match 'invalid_grant') { throw 'Google baglantisinin suresi doldu ya da izin geri alindi; Google ile yeniden baglan.' }
        throw
    }
    return [string]$t.access_token
}
function Find-DriveDosya([string]$Erisim) {
    $u = Get-GoogleUclar
    $q = [Uri]::EscapeDataString("name='$GoogleDosyaAdi'")
    $r = Invoke-RestMethod -Uri ($u.Drive + '/files?spaces=appDataFolder&fields=files(id,modifiedTime)&q=' + $q) -Headers @{ Authorization = "Bearer $Erisim" } -TimeoutSec 30
    return @($r.files | Where-Object { $_ })[0]
}
function Get-DriveIcerik([string]$Erisim, [string]$Kimlik) {
    $u = Get-GoogleUclar
    $r = Invoke-WebRequest -UseBasicParsing -Uri ($u.Drive + '/files/' + $Kimlik + '?alt=media') -Headers @{ Authorization = "Bearer $Erisim" } -TimeoutSec 30
    return [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
}
function Send-DriveIcerik([string]$Erisim, [string]$Kimlik, [string]$Icerik) {
    $u = Get-GoogleUclar
    $h = @{ Authorization = "Bearer $Erisim" }
    if ($Kimlik) {
        return Invoke-RestMethod -Method Patch -Uri ($u.Yukle + '/files/' + $Kimlik + '?uploadType=media&fields=id,modifiedTime') -Headers $h -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes($Icerik)) -TimeoutSec 60
    }
    $sinir = 'repokurulum' + [guid]::NewGuid().ToString('N')
    $ust = '{"name":"' + $GoogleDosyaAdi + '","parents":["appDataFolder"]}'
    $govde = "--$sinir`r`nContent-Type: application/json; charset=UTF-8`r`n`r`n$ust`r`n--$sinir`r`nContent-Type: application/json`r`n`r`n$Icerik`r`n--$sinir--`r`n"
    return Invoke-RestMethod -Method Post -Uri ($u.Yukle + '/files?uploadType=multipart&fields=id,modifiedTime') -Headers $h -ContentType "multipart/related; boundary=$sinir" -Body ([Text.Encoding]::UTF8.GetBytes($govde)) -TimeoutSec 60
}
