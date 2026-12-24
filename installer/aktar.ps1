# repokurulum
param([string]$Disa, [string]$Ice, [string]$Goster, [string]$GoogleBagla, [switch]$GoogleOtomatik, [switch]$GoogleKes)
$ErrorActionPreference = 'Stop'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Tur = 200000
$Yapilandirma = Join-Path $PSScriptRoot 'bilesenler.json'
. (Join-Path $PSScriptRoot 'google.ps1')

$TurAlt = 100000; $TurUst = 2000000
function Get-SabitAdlar {
    $adlar = New-Object System.Collections.Generic.List[string]
    try {
        $c = [IO.File]::ReadAllText($Yapilandirma, $Utf8) | ConvertFrom-Json
        foreach ($b in @($c.bilesenler)) { foreach ($g in @($b.gizli)) { if ($g -and $g.ad -and -not $adlar.Contains([string]$g.ad)) { $adlar.Add([string]$g.ad) } } }
    } catch { }
    foreach ($ad in 'GLM_MODEL', 'GOOGLE_API_KEY') { if (-not $adlar.Contains($ad)) { $adlar.Add($ad) } }
    return $adlar
}
function Test-IzinliAd([string]$Ad) {
    if ($Ad -cmatch '^GITHUB_(PAT|GIRIS|MCP)_[A-Za-z0-9_]{1,64}$') { return $true }
    if ($null -eq $script:SabitAdlar) { $script:SabitAdlar = Get-SabitAdlar }
    return $script:SabitAdlar.Contains($Ad)
}
function Test-IzinliDeger([string]$Deger) { return ($Deger -and $Deger.Length -le 8192 -and $Deger -notmatch "[\r\n\x00]") }
function Test-GithubDegeri([string]$Ad, [string]$Deger) {
    if ($Ad -like 'GITHUB_PAT_*') { return ($Deger -cmatch '^(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_.-]{10,2048}$') }
    if ($Ad -like 'GITHUB_GIRIS_*') { return ($Deger -cmatch '^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$') }
    if ($Ad -like 'GITHUB_MCP_*') { return ($Deger -cmatch '^github(-[a-z0-9_-]{1,40})?$') }
    return $true
}
function Get-AnahtarAdlari {
    $adlar = New-Object System.Collections.Generic.List[string]
    try {
        $c = [IO.File]::ReadAllText($Yapilandirma, $Utf8) | ConvertFrom-Json
        foreach ($b in @($c.bilesenler)) { foreach ($g in @($b.gizli)) { if ($g -and $g.ad -and -not $adlar.Contains([string]$g.ad)) { $adlar.Add([string]$g.ad) } } }
    } catch { }
    foreach ($ad in 'GLM_MODEL', 'GOOGLE_API_KEY') { if (-not $adlar.Contains($ad)) { $adlar.Add($ad) } }
    $tum = @{}
    foreach ($kapsam in 'Process', 'User') { foreach ($k in @([Environment]::GetEnvironmentVariables($kapsam).Keys)) { $tum[[string]$k] = $true } }
    foreach ($k in @($tum.Keys | Sort-Object)) { if ($k -match '^GITHUB_(PAT|GIRIS|MCP)_.+$' -and -not $adlar.Contains($k)) { $adlar.Add($k) } }
    return $adlar
}
function Get-Deger([string]$Ad) {
    $v = [Environment]::GetEnvironmentVariable($Ad, 'User')
    if (-not $v) { $v = [Environment]::GetEnvironmentVariable($Ad, 'Process') }
    return $v
}
function Get-Turetilmis([string]$Sifre, [byte[]]$Tuz, [int]$Kac) {
    $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Sifre, $Tuz, $Kac, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    $b = $kdf.GetBytes(64)
    $kdf.Dispose()
    return ,$b
}
function Get-Imza([byte[]]$Anahtar, [byte[]]$Veri) {
    $h = New-Object System.Security.Cryptography.HMACSHA256(, $Anahtar)
    $s = $h.ComputeHash($Veri)
    $h.Dispose()
    return ,$s
}
function Invoke-Akis([byte[]]$Anahtar, [byte[]]$Nonce, [byte[]]$Veri) {
    $h = New-Object System.Security.Cryptography.HMACSHA256(, $Anahtar)
    $cikti = New-Object byte[] $Veri.Length
    $blok = $null
    for ($i = 0; $i -lt $Veri.Length; $i++) {
        if ($i % 32 -eq 0) {
            $sayac = [BitConverter]::GetBytes([uint32][math]::Floor($i / 32))
            if ([BitConverter]::IsLittleEndian) { [Array]::Reverse($sayac) }
            $blok = $h.ComputeHash([byte[]]($Nonce + $sayac))
        }
        $cikti[$i] = [byte]($Veri[$i] -bxor $blok[$i % 32])
    }
    $h.Dispose()
    return ,$cikti
}
function Get-Rastgele([int]$n) {
    $b = New-Object byte[] $n
    $r = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $r.GetBytes($b); $r.Dispose()
    return ,$b
}
function New-Zarf([string]$Sifre, $Ortam) {
    if (-not $Sifre -or $Sifre.Length -lt 8) { throw 'Sifre en az 8 karakter olmali.' }
    $icerik = [ordered]@{ repokurulum_aktarim = 1; tarih = (Get-Date).ToString('o'); ortam = $Ortam }
    $acik = $Utf8.GetBytes(($icerik | ConvertTo-Json -Depth 5 -Compress))
    $tuz = Get-Rastgele 16; $nonce = Get-Rastgele 16
    $k = Get-Turetilmis $Sifre $tuz $Tur
    $kSif = [byte[]]$k[0..31]; $kImza = [byte[]]$k[32..63]
    $sifreli = Invoke-Akis $kSif $nonce $acik
    $imza = Get-Imza $kImza ([byte[]]($tuz + $nonce + $sifreli))
    $zarf = [ordered]@{
        bicim = 'repokurulum-anahtar-1'; kdf = 'pbkdf2-sha256'; tur = $Tur
        tuz = [Convert]::ToBase64String($tuz); nonce = [Convert]::ToBase64String($nonce)
        veri = [Convert]::ToBase64String($sifreli); imza = [Convert]::ToBase64String($imza)
    }
    return ($zarf | ConvertTo-Json)
}
function Read-Zarf([string]$Json, [string]$Sifre) {
    $z = $Json | ConvertFrom-Json
    if ($z.bicim -ne 'repokurulum-anahtar-1') { throw 'Bu dosya bir Repo Kurulum anahtar dosyasi degil.' }
    $tuz = [Convert]::FromBase64String($z.tuz); $nonce = [Convert]::FromBase64String($z.nonce)
    $sifreli = [Convert]::FromBase64String($z.veri); $imza = [Convert]::FromBase64String($z.imza)
    $dosyaTur = 0
    if (-not [int]::TryParse([string]$z.tur, [ref]$dosyaTur) -or $dosyaTur -lt $TurAlt -or $dosyaTur -gt $TurUst) { throw 'Dosya gecersiz (sifreleme ayari kabul edilmiyor).' }
    if ($tuz.Length -ne 16 -or $nonce.Length -ne 16 -or $imza.Length -ne 32) { throw 'Dosya gecersiz.' }
    $k = Get-Turetilmis $Sifre $tuz $dosyaTur
    $kSif = [byte[]]$k[0..31]; $kImza = [byte[]]$k[32..63]
    $beklenen = Get-Imza $kImza ([byte[]]($tuz + $nonce + $sifreli))
    $fark = $beklenen.Length -bxor $imza.Length
    for ($i = 0; $i -lt [math]::Min($beklenen.Length, $imza.Length); $i++) { $fark = $fark -bor ($beklenen[$i] -bxor $imza[$i]) }
    if ($fark -ne 0) { throw 'Sifre yanlis ya da dosya bozuk.' }
    $acik = Invoke-Akis $kSif $nonce $sifreli
    return ($Utf8.GetString($acik) | ConvertFrom-Json)
}
function Get-YerelOrtam {
    $ortam = [ordered]@{}
    foreach ($ad in (Get-AnahtarAdlari)) { $v = Get-Deger $ad; if ($v -and (Test-IzinliAd $ad) -and (Test-IzinliDeger $v) -and (Test-GithubDegeri $ad $v)) { $ortam[$ad] = $v } }
    return $ortam
}
function Select-Izinli($Tablo) {
    $t = [ordered]@{}
    $script:Reddedilen = @()
    foreach ($ad in @($Tablo.Keys)) {
        if ((Test-IzinliAd $ad) -and (Test-IzinliDeger ([string]$Tablo[$ad])) -and (Test-GithubDegeri $ad ([string]$Tablo[$ad]))) { $t[$ad] = [string]$Tablo[$ad] } else { $script:Reddedilen += $ad }
    }
    return $t
}
function Set-Ortam($Degerler) {
    $adlar = @()
    $Degerler = Select-Izinli $Degerler
    if ($script:Reddedilen) { [Console]::Error.WriteLine('Izin verilmeyen adlar atlandi: ' + (@($script:Reddedilen | Select-Object -First 20) -join ', ')) }
    foreach ($ad in @($Degerler.Keys)) {
        [Environment]::SetEnvironmentVariable($ad, [string]$Degerler[$ad], 'User')
        Set-Item -Path ('Env:' + $ad) -Value ([string]$Degerler[$ad])
        $adlar += $ad
    }
    $gb = Join-Path $env:USERPROFILE '.claude\repokurulum-github.ps1'
    if ((Test-Path -LiteralPath $gb) -and ($adlar -match '^GITHUB_PAT_')) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gb -Yenile | Out-Null
    }
    return $adlar
}
function ConvertTo-Tablo($Nesne) {
    $t = [ordered]@{}
    if ($Nesne) { foreach ($p in $Nesne.PSObject.Properties) { $t[$p.Name] = [string]$p.Value } }
    return $t
}
function Get-Ozet($Tablo) {
    $metin = (@($Tablo.Keys) | Sort-Object | ForEach-Object { $_ + '=' + $Tablo[$_] }) -join "`n"
    $sha = [Security.Cryptography.SHA256]::Create()
    $o = [BitConverter]::ToString($sha.ComputeHash($Utf8.GetBytes($metin)))
    $sha.Dispose()
    return $o
}
function Export-Anahtarlar([string]$Dosya, [string]$Sifre) {
    $ortam = Get-YerelOrtam
    if ($ortam.Count -eq 0) { throw 'Bu bilgisayarda aktarilacak anahtar bulunamadi.' }
    [IO.File]::WriteAllText($Dosya, (New-Zarf $Sifre $ortam), $Utf8)
    return @($ortam.Keys)
}
function Read-Anahtarlar([string]$Dosya, [string]$Sifre) { return (Read-Zarf ([IO.File]::ReadAllText($Dosya, $Utf8)) $Sifre) }
function Import-Anahtarlar([string]$Dosya, [string]$Sifre) {
    $icerik = Read-Anahtarlar $Dosya $Sifre
    return (Set-Ortam (ConvertTo-Tablo $icerik.ortam))
}
function Sync-Google {
    $d = Read-GoogleDurum
    if (-not $d -or -not $d.yenileme) { return $null }
    $erisim = Get-GoogleErisim (Unprotect-Yerel $d.yenileme)
    $sifre = Unprotect-Yerel $d.sifre
    $dosya = Find-DriveDosya $erisim
    $uzak = [ordered]@{}
    $alinan = @()
    if ($dosya) {
        $uzak = Select-Izinli (ConvertTo-Tablo (Read-Zarf (Get-DriveIcerik $erisim $dosya.id) $sifre).ortam)
        if ([string]$dosya.modifiedTime -ne [string]$d.son_esitleme) {
            $degisen = [ordered]@{}
            foreach ($k in @($uzak.Keys)) { if ((Get-Deger $k) -cne $uzak[$k]) { $degisen[$k] = $uzak[$k] } }
            if ($degisen.Count -gt 0) { $alinan = @(Set-Ortam $degisen) }
        }
    }
    $birlesik = [ordered]@{}
    foreach ($k in @($uzak.Keys)) { $birlesik[$k] = $uzak[$k] }
    $yerel = Get-YerelOrtam
    foreach ($k in @($yerel.Keys)) { $birlesik[$k] = [string]$yerel[$k] }
    $gonderildi = $false
    $son = if ($dosya) { [string]$dosya.modifiedTime } else { '' }
    if ($birlesik.Count -gt 0 -and (-not $dosya -or (Get-Ozet $birlesik) -ne (Get-Ozet $uzak))) {
        $r = Send-DriveIcerik $erisim $(if ($dosya) { $dosya.id } else { '' }) (New-Zarf $sifre $birlesik)
        $son = [string]$r.modifiedTime
        $gonderildi = $true
    }
    $d.son_esitleme = $son
    Save-GoogleDurum $d
    return [pscustomobject]@{ Eposta = [string]$d.eposta; Alinan = $alinan; Gonderildi = $gonderildi; Sayi = $birlesik.Count }
}
function Connect-GoogleHesap([string]$Eposta, [scriptblock]$SifreIste) {
    $o = Connect-Google $Eposta
    if ($Eposta -and $o.Eposta -and $o.Eposta -ine $Eposta.Trim()) { throw ("Google'da farkli bir hesapla giris yapildi ($($o.Eposta)); yazdigin adres $Eposta. Dogru hesabi secip tekrar dene.") }
    $erisim = $o.Erisim
    $dosya = Find-DriveDosya $erisim
    $alinan = @()
    $son = ''
    if ($dosya) {
        $json = Get-DriveIcerik $erisim $dosya.id
        $icerik = $null
        while ($true) {
            $s = & $SifreIste $false
            if (-not $s) { throw 'Sifre girilmedi; Google baglantisi kaydedilmedi.' }
            if ($s -eq '::YENI::') { break }
            try { $icerik = Read-Zarf $json $s; break } catch { if ($env:REPOKURULUM_AKTAR_SIFRE -or $_.Exception.Message -notmatch 'Sifre yanlis') { throw }; $script:SifreHatasi = $true }
        }
        if ($icerik) {
            $alinan = @(Set-Ortam (ConvertTo-Tablo $icerik.ortam))
            $son = [string]$dosya.modifiedTime
        } else {
            $s = & $SifreIste $true
            if (-not $s) { throw 'Sifre girilmedi; Google baglantisi kaydedilmedi.' }
            $yerel = Get-YerelOrtam
            if ($yerel.Count -eq 0) { throw 'Bu bilgisayarda anahtar yok; yeni yedek olusturulamadi.' }
            $son = [string](Send-DriveIcerik $erisim $dosya.id (New-Zarf $s $yerel)).modifiedTime
        }
    } else {
        $s = & $SifreIste $true
        if (-not $s) { throw 'Sifre girilmedi; Google baglantisi kaydedilmedi.' }
    }
    $adres = if ($o.Eposta) { $o.Eposta } else { $Eposta }
    Save-GoogleDurum ([pscustomobject]@{ eposta = $adres; yenileme = (Protect-Yerel $o.Yenileme); sifre = (Protect-Yerel $s); son_esitleme = $son })
    $e = Sync-Google
    return [pscustomobject]@{ Eposta = $adres; Alinan = $alinan; Gonderildi = $e.Gonderildi; Sayi = $e.Sayi; VardiYedek = [bool]$dosya }
}
function Get-SifreOrtamdan([bool]$Tekrar) {
    $s = $env:REPOKURULUM_AKTAR_SIFRE
    if (-not $s) { $g = Read-Host 'Sifre' -AsSecureString; $s = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($g)) }
    return $s
}

if ($GoogleOtomatik) {
    try {
        $e = Sync-Google
        if (-not $e) { 'GOOGLE: bagli degil'; exit 0 }
        'GOOGLE ESITLENDI: {0} | alinan: {1} | gonderildi: {2} | toplam: {3}' -f $e.Eposta, $(if ($e.Alinan) { $e.Alinan -join ', ' } else { 'yok' }), $e.Gonderildi, $e.Sayi
        exit 0
    } catch { 'GOOGLE HATA: ' + $_.Exception.Message; exit 1 }
}
if ($GoogleBagla) {
    try {
        $r = Connect-GoogleHesap $GoogleBagla { param($t) Get-SifreOrtamdan $t }
        'GOOGLE BAGLANDI: {0} | yuklenen: {1} | yedek: {2} anahtar' -f $r.Eposta, $(if ($r.Alinan) { $r.Alinan -join ', ' } else { 'yok' }), $r.Sayi
        exit 0
    } catch { 'GOOGLE HATA: ' + $_.Exception.Message; exit 1 }
}
if ($GoogleKes) { Remove-Item -LiteralPath $GoogleDurumYolu -Force -ErrorAction SilentlyContinue; 'GOOGLE: baglanti kaldirildi'; exit 0 }
if ($Goster) {
    $s = Get-SifreOrtamdan $false
    try { $i = Read-Anahtarlar $Goster $s } catch { 'HATA: ' + $_.Exception.Message; exit 1 }
    foreach ($p in $i.ortam.PSObject.Properties) { '{0} ({1} karakter)' -f $p.Name, ([string]$p.Value).Length }
    exit 0
}
if ($Disa -or $Ice) {
    $s = Get-SifreOrtamdan $false
    try {
        if ($Disa) { $a = Export-Anahtarlar $Disa $s; 'DISA AKTARILDI: ' + ($a -join ', ') }
        else { $a = Import-Anahtarlar $Ice $s; 'ICE AKTARILDI: ' + ($a -join ', ') }
        exit 0
    } catch { 'HATA: ' + $_.Exception.Message; exit 1 }
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$script:UiPompa = { [System.Windows.Forms.Application]::DoEvents() }
$Renk = @{
    Zemin = [System.Drawing.Color]::FromArgb(246, 247, 249); Kart = [System.Drawing.Color]::White
    Vurgu = [System.Drawing.Color]::FromArgb(217, 119, 87); VurguKoyu = [System.Drawing.Color]::FromArgb(191, 98, 68)
    Yazi = [System.Drawing.Color]::FromArgb(31, 35, 40); Soluk = [System.Drawing.Color]::FromArgb(101, 109, 118)
    Cizgi = [System.Drawing.Color]::FromArgb(222, 226, 231); Yesil = [System.Drawing.Color]::FromArgb(26, 127, 55)
}
function New-Yazi([float]$Boy, [System.Drawing.FontStyle]$Stil = 'Regular') { return New-Object System.Drawing.Font('Segoe UI', $Boy, $Stil) }
function New-Dugme2([string]$Metin, [int]$X, [int]$Y, [int]$G, [bool]$Ana) {
    $d = New-Object System.Windows.Forms.Button
    $d.Text = $Metin; $d.SetBounds($X, $Y, $G, 34); $d.FlatStyle = 'Flat'; $d.Cursor = 'Hand'; $d.Font = New-Yazi 9.5
    if ($Ana) {
        $d.BackColor = $Renk.Vurgu; $d.ForeColor = [System.Drawing.Color]::White; $d.FlatAppearance.BorderSize = 0; $d.FlatAppearance.MouseOverBackColor = $Renk.VurguKoyu
        $d.add_EnabledChanged({ if ($this.Enabled) { $this.BackColor = $Renk.Vurgu } else { $this.BackColor = $Renk.Cizgi } })
    }
    else { $d.BackColor = $Renk.Kart; $d.ForeColor = $Renk.Yazi; $d.FlatAppearance.BorderColor = $Renk.Cizgi; $d.FlatAppearance.MouseOverBackColor = $Renk.Zemin }
    return $d
}
function New-Kart([string]$Baslik, [int]$Y, [int]$H) {
    $p = New-Object System.Windows.Forms.Panel
    $p.SetBounds(16, $Y, 568, $H); $p.BackColor = $Renk.Kart
    $p.add_Paint({ param($s, $e) $k = New-Object System.Drawing.Pen($Renk.Cizgi); $e.Graphics.DrawRectangle($k, 0, 0, $s.Width - 1, $s.Height - 1); $k.Dispose() })
    $l = New-Object System.Windows.Forms.Label; $l.Text = $Baslik; $l.Font = New-Yazi 11 'Bold'; $l.ForeColor = $Renk.Yazi; $l.SetBounds(16, 12, 530, 24)
    $p.Controls.Add($l)
    return $p
}
function Read-Sifre([string]$Baslik, [bool]$Tekrar, [string]$Uyari, [bool]$Unuttum = $false) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $Baslik; $f.ClientSize = New-Object System.Drawing.Size(400, $(if ($Tekrar) { 196 } else { 140 }))
    $f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.TopMost = $true
    $f.Font = New-Yazi 9.5; $f.BackColor = $Renk.Kart
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = $(if ($Uyari) { $Uyari } else { 'Sifre (en az 8 karakter):' }); $l1.SetBounds(16, 14, 368, 20)
    if ($Uyari) { $l1.ForeColor = [System.Drawing.Color]::FromArgb(207, 34, 46) }
    $t1 = New-Object System.Windows.Forms.TextBox; $t1.UseSystemPasswordChar = $true; $t1.SetBounds(16, 38, 368, 26)
    $f.Controls.AddRange(@($l1, $t1))
    $y = 84; $t2 = $null
    if ($Tekrar) {
        $l2 = New-Object System.Windows.Forms.Label; $l2.Text = 'Sifre (tekrar):'; $l2.SetBounds(16, 74, 368, 20)
        $t2 = New-Object System.Windows.Forms.TextBox; $t2.UseSystemPasswordChar = $true; $t2.SetBounds(16, 98, 368, 26)
        $f.Controls.AddRange(@($l2, $t2)); $y = 142
    }
    $ok = New-Dugme2 'Tamam' 196 $y 90 $true; $ok.DialogResult = 'OK'
    $ip = New-Dugme2 'Vazgec' 294 $y 90 $false; $ip.DialogResult = 'Cancel'
    $f.Controls.AddRange(@($ok, $ip)); $f.AcceptButton = $ok; $f.CancelButton = $ip
    if ($Unuttum) {
        $un = New-Object System.Windows.Forms.LinkLabel; $un.Text = 'Sifremi unuttum'; $un.SetBounds(16, $y + 8, 170, 20)
        $un.add_LinkClicked({ $f.DialogResult = 'Retry'; $f.Close() })
        $f.Controls.Add($un)
    }
    while ($true) {
        $c = $f.ShowDialog()
        if ($c -eq 'Retry') {
            $f.Dispose()
            $m = "Google'daki yedek, BU bilgisayardaki anahtarlarla ve yeni bir sifreyle degistirilecek. Diger bilgisayarlarda bu yedege eklenmis ama burada olmayan anahtarlar kaybolur.`r`n`r`nDevam edilsin mi?"
            if ([System.Windows.Forms.MessageBox]::Show($m, 'Sifremi unuttum', 'YesNo', 'Warning') -eq 'Yes') { return '::YENI::' }
            return $null
        }
        if ($c -ne 'OK') { $f.Dispose(); return $null }
        $s = $t1.Text
        if ($s.Length -lt 8) { [System.Windows.Forms.MessageBox]::Show('Sifre en az 8 karakter olmali.', 'Anahtarlar') | Out-Null; continue }
        if ($Tekrar -and $s -cne $t2.Text) { [System.Windows.Forms.MessageBox]::Show('Iki sifre ayni degil.', 'Anahtarlar') | Out-Null; continue }
        $f.Dispose(); return $s
    }
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Anahtarlar ve Google hesabi'
$form.ClientSize = New-Object System.Drawing.Size(600, 580)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false; $form.TopMost = $true
$form.Font = New-Yazi 9.5; $form.BackColor = $Renk.Zemin
$baslik = New-Object System.Windows.Forms.Label; $baslik.Text = 'Anahtarlarin her bilgisayarda hazir olsun'; $baslik.Font = New-Yazi 14 'Bold'; $baslik.ForeColor = $Renk.Yazi; $baslik.SetBounds(16, 14, 568, 30)
$alt = New-Object System.Windows.Forms.Label; $alt.Text = 'API anahtarlari ve GitHub hesaplari senin sifrenle sifrelenir; sifre olmadan kimse acamaz.'; $alt.ForeColor = $Renk.Soluk; $alt.SetBounds(16, 46, 568, 20)

$kG = New-Kart 'Google hesabi ile otomatik esitleme' 76 240
$gDurum = New-Object System.Windows.Forms.Label; $gDurum.SetBounds(16, 40, 536, 40); $gDurum.ForeColor = $Renk.Soluk
$gEtiket = New-Object System.Windows.Forms.Label; $gEtiket.Text = 'Gmail adresi:'; $gEtiket.SetBounds(16, 88, 100, 22); $gEtiket.ForeColor = $Renk.Yazi
$gPosta = New-Object System.Windows.Forms.TextBox; $gPosta.SetBounds(118, 86, 434, 26)
$bBagla = New-Dugme2 'Google ile baglan' 16 124 200 $true
$bKes = New-Dugme2 'Baglantiyi kes' 224 124 150 $false
$gNot = New-Object System.Windows.Forms.Label; $gNot.SetBounds(16, 168, 536, 62); $gNot.ForeColor = $Renk.Soluk
$gNot.Text = "Baglandigin anda esitleme baslar: anahtarlar Google Drive'inin gizli uygulama klasorune yedeklenir ya da oradan yuklenir. Sonra elle bir sey yapman gerekmez; acilista, kurulumdan sonra ve anahtar degisince kendiliginden esitlenir."
$kG.Controls.AddRange(@($gDurum, $gEtiket, $gPosta, $bBagla, $bKes, $gNot))

$kD = New-Kart 'Dosya ile aktarma (internetsiz)' 328 112
$bDisa = New-Dugme2 'Disa aktar (bu bilgisayardan)' 16 46 260 $false
$bIce = New-Dugme2 'Ice aktar (dosyadan)' 292 46 260 $false
$kD.Controls.AddRange(@($bDisa, $bIce))

$sonuc = New-Object System.Windows.Forms.TextBox; $sonuc.Multiline = $true; $sonuc.ReadOnly = $true; $sonuc.ScrollBars = 'Vertical'
$sonuc.SetBounds(16, 452, 568, 112); $sonuc.BackColor = $Renk.Kart; $sonuc.BorderStyle = 'FixedSingle'
$form.Controls.AddRange(@($baslik, $alt, $kG, $kD, $sonuc))

function Update-GoogleDurum {
    $d = Read-GoogleDurum
    if (-not (Get-GoogleIstemci)) {
        $gDurum.Text = "Google baglantisi bu kurulumda henuz ayarlanmamis (bir kez yapilir; docs\GOOGLE-KURULUM.md). Dosya ile aktarmayi kullanabilirsin."
        $gDurum.ForeColor = $Renk.Soluk; foreach ($c in $bBagla, $bKes, $gPosta) { $c.Enabled = $false }
    } elseif ($d -and $d.yenileme) {
        $gDurum.Text = "Bagli: $($d.eposta)`r`nAnahtarlar bu hesapla otomatik esitlenir."
        $gDurum.ForeColor = $Renk.Yesil; $gPosta.Text = [string]$d.eposta
        $bKes.Enabled = $true; $bBagla.Text = 'Baska hesapla baglan'
    } else {
        $gDurum.Text = 'Bagli degil. Gmail adresini yaz ve baglan.'
        $gDurum.ForeColor = $Renk.Soluk; $bKes.Enabled = $false; $bBagla.Text = 'Google ile baglan'
    }
}
function Invoke-Mesgul([scriptblock]$Is) {
    $form.UseWaitCursor = $true
    foreach ($c in $bBagla, $bKes, $bDisa, $bIce) { $c.Enabled = $false }
    [System.Windows.Forms.Application]::DoEvents()
    try { & $Is } catch { $sonuc.Text = 'HATA: ' + $_.Exception.Message }
    $form.UseWaitCursor = $false
    $bDisa.Enabled = $true; $bIce.Enabled = $true; $bBagla.Enabled = $true
    Update-GoogleDurum
}
$bBagla.add_Click({
    Invoke-Mesgul {
        $script:SifreHatasi = $false
        $sonuc.Text = 'Tarayicida Google giris sayfasi acildi. Hesabini sec ve izin ver; bu pencere bekliyor...'
        $r = Connect-GoogleHesap $gPosta.Text.Trim() {
            param($Yeni)
            if ($Yeni) { return (Read-Sifre 'Google yedegi icin sifre belirle' $true '') }
            $u = if ($script:SifreHatasi) { 'Sifre yanlis. Google yedeginin sifresini tekrar gir:' } else { "Bu Google hesabinda yedek var. Yedegin sifresi:" }
            return (Read-Sifre 'Google yedeginin sifresi' $false $u $true)
        }
        if ($r.VardiYedek) { $sonuc.Text = "Baglandi: $($r.Eposta)`r`nYuklenen anahtarlar: $(if ($r.Alinan) { $r.Alinan -join ', ' } else { 'degisiklik yok' })`r`nRepo Kurulum'da 'Durumu Yenile'ye bas; artik anahtar sorulmaz." }
        else { $sonuc.Text = "Baglandi: $($r.Eposta)`r`nBu bilgisayardaki $($r.Sayi) anahtar Google'a sifreli olarak yedeklendi.`r`nDiger bilgisayarda ayni Gmail ile baglanip ayni sifreyi gir." }
    }
})
function Invoke-OtoEsitle([string]$Onek) {
    $d = Read-GoogleDurum
    if (-not $d -or -not $d.yenileme -or -not (Get-GoogleIstemci)) { return }
    Invoke-Mesgul {
        $e = Sync-Google
        $sonuc.Text = $Onek + "Google ile esitlendi ($($e.Eposta)): alinan $(if ($e.Alinan) { $e.Alinan -join ', ' } else { 'yok' }), gonderilen $(if ($e.Gonderildi) { 'evet' } else { 'gerek yoktu' }); toplam $($e.Sayi) anahtar."
    }
}
$bKes.add_Click({
    if ([System.Windows.Forms.MessageBox]::Show("Bu bilgisayarin Google baglantisi kaldirilsin mi?`r`nAnahtarlar bu bilgisayarda kalir; Google'daki yedek silinmez.", 'Anahtarlar', 'YesNo') -ne 'Yes') { return }
    Remove-Item -LiteralPath $GoogleDurumYolu -Force -ErrorAction SilentlyContinue
    $sonuc.Text = 'Google baglantisi kaldirildi.'
    Update-GoogleDurum
})
$bDisa.add_Click({
    $kd = New-Object System.Windows.Forms.SaveFileDialog
    $kd.Filter = 'Repo Kurulum anahtar dosyasi (*.rka)|*.rka'; $kd.FileName = 'repokurulum-anahtarlar.rka'
    $kd.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    if ($kd.ShowDialog() -ne 'OK') { return }
    $s = Read-Sifre 'Dosya sifresi belirle' $true ''
    if (-not $s) { return }
    Invoke-Mesgul { $a = Export-Anahtarlar $kd.FileName $s; $sonuc.Text = "Kaydedildi: $($kd.FileName)`r`n$($a.Count) anahtar: $($a -join ', ')`r`nDosyayi yeni bilgisayara tasi ve orada 'Ice aktar' de; sonra sil." }
})
$bIce.add_Click({
    $script:IceSonuc = $null
    $ad = New-Object System.Windows.Forms.OpenFileDialog
    $ad.Filter = 'Repo Kurulum anahtar dosyasi (*.rka)|*.rka|Tum dosyalar|*.*'
    $ad.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    if ($ad.ShowDialog() -ne 'OK') { return }
    $s = Read-Sifre 'Dosya sifresi' $false ''
    if (-not $s) { return }
    Invoke-Mesgul { $a = Import-Anahtarlar $ad.FileName $s; $script:IceSonuc = "$($a.Count) anahtar tanimlandi: $($a -join ', ')`r`nRepo Kurulum'da 'Durumu Yenile'ye bas; anahtar sorulmaz. Dosyayi artik silebilirsin.`r`n"; $sonuc.Text = $script:IceSonuc }
    if ($script:IceSonuc) { Invoke-OtoEsitle $script:IceSonuc }
})
Update-GoogleDurum
if ($env:REPOKURULUM_ARAYUZ_TEST -ne '1') { $form.add_Shown({ Invoke-OtoEsitle '' }) }
if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') {
    $form.add_Shown({
        try {
            for ($i = 0; $i -lt 10; $i++) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
            $bmp = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
            $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)))
            $ld = Join-Path $env:LOCALAPPDATA 'RepoKurulum\logs'; New-Item -ItemType Directory -Force -Path $ld | Out-Null
            $bmp.Save((Join-Path $ld 'aktar.png'), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
        } catch { }
        [Console]::WriteLine('AKTAR_ARAYUZ_OK'); $form.Close()
    })
}
[void]$form.ShowDialog()
