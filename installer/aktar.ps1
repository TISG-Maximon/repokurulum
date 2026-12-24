# repokurulum
param([string]$Disa, [string]$Ice, [string]$Goster)
$ErrorActionPreference = 'Stop'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Tur = 200000
$Yapilandirma = Join-Path $PSScriptRoot 'bilesenler.json'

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
function Get-Turetilmis([string]$Sifre, [byte[]]$Tuz) {
    $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($Sifre, $Tuz, $Tur, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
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
function Export-Anahtarlar([string]$Dosya, [string]$Sifre) {
    $ortam = [ordered]@{}
    foreach ($ad in (Get-AnahtarAdlari)) { $v = Get-Deger $ad; if ($v) { $ortam[$ad] = $v } }
    if ($ortam.Count -eq 0) { throw 'Bu bilgisayarda aktarilacak anahtar bulunamadi.' }
    $icerik = [ordered]@{ repokurulum_aktarim = 1; tarih = (Get-Date).ToString('o'); ortam = $ortam }
    $acik = $Utf8.GetBytes(($icerik | ConvertTo-Json -Depth 5 -Compress))
    $tuz = Get-Rastgele 16; $nonce = Get-Rastgele 16
    $k = Get-Turetilmis $Sifre $tuz
    $kSif = [byte[]]$k[0..31]; $kImza = [byte[]]$k[32..63]
    $sifreli = Invoke-Akis $kSif $nonce $acik
    $imza = Get-Imza $kImza ([byte[]]($tuz + $nonce + $sifreli))
    $zarf = [ordered]@{
        bicim = 'repokurulum-anahtar-1'; kdf = 'pbkdf2-sha256'; tur = $Tur
        tuz = [Convert]::ToBase64String($tuz); nonce = [Convert]::ToBase64String($nonce)
        veri = [Convert]::ToBase64String($sifreli); imza = [Convert]::ToBase64String($imza)
    }
    [IO.File]::WriteAllText($Dosya, ($zarf | ConvertTo-Json), $Utf8)
    return @($ortam.Keys)
}
function Read-Anahtarlar([string]$Dosya, [string]$Sifre) {
    $z = [IO.File]::ReadAllText($Dosya, $Utf8) | ConvertFrom-Json
    if ($z.bicim -ne 'repokurulum-anahtar-1') { throw 'Bu dosya bir Repo Kurulum anahtar dosyasi degil.' }
    $tuz = [Convert]::FromBase64String($z.tuz); $nonce = [Convert]::FromBase64String($z.nonce)
    $sifreli = [Convert]::FromBase64String($z.veri); $imza = [Convert]::FromBase64String($z.imza)
    $script:Tur = [int]$z.tur
    $k = Get-Turetilmis $Sifre $tuz
    $kSif = [byte[]]$k[0..31]; $kImza = [byte[]]$k[32..63]
    $beklenen = Get-Imza $kImza ([byte[]]($tuz + $nonce + $sifreli))
    $fark = $beklenen.Length -bxor $imza.Length
    for ($i = 0; $i -lt [math]::Min($beklenen.Length, $imza.Length); $i++) { $fark = $fark -bor ($beklenen[$i] -bxor $imza[$i]) }
    if ($fark -ne 0) { throw 'Sifre yanlis ya da dosya bozuk.' }
    $acik = Invoke-Akis $kSif $nonce $sifreli
    return ($Utf8.GetString($acik) | ConvertFrom-Json)
}
function Import-Anahtarlar([string]$Dosya, [string]$Sifre) {
    $icerik = Read-Anahtarlar $Dosya $Sifre
    $adlar = @()
    foreach ($p in $icerik.ortam.PSObject.Properties) {
        if ($p.Name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') { continue }
        [Environment]::SetEnvironmentVariable($p.Name, [string]$p.Value, 'User')
        Set-Item -Path ('Env:' + $p.Name) -Value ([string]$p.Value)
        $adlar += $p.Name
    }
    $gb = Join-Path $env:USERPROFILE '.claude\repokurulum-github.ps1'
    if ((Test-Path -LiteralPath $gb) -and ($adlar -match '^GITHUB_PAT_')) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $gb -Yenile | Out-Null
    }
    return $adlar
}

if ($Goster) {
    $s = $env:REPOKURULUM_AKTAR_SIFRE
    if (-not $s) { $g = Read-Host 'Sifre' -AsSecureString; $s = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($g)) }
    try { $i = Read-Anahtarlar $Goster $s } catch { 'HATA: ' + $_.Exception.Message; exit 1 }
    foreach ($p in $i.ortam.PSObject.Properties) { '{0} ({1} karakter)' -f $p.Name, ([string]$p.Value).Length }
    exit 0
}
if ($Disa -or $Ice) {
    $s = $env:REPOKURULUM_AKTAR_SIFRE
    if (-not $s) { $g = Read-Host 'Sifre' -AsSecureString; $s = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($g)) }
    try {
        if ($Disa) { $a = Export-Anahtarlar $Disa $s; 'DISA AKTARILDI: ' + ($a -join ', ') }
        else { $a = Import-Anahtarlar $Ice $s; 'ICE AKTARILDI: ' + ($a -join ', ') }
        exit 0
    } catch { 'HATA: ' + $_.Exception.Message; exit 1 }
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
function Read-Sifre([string]$Baslik, [bool]$Tekrar) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $Baslik; $f.Size = New-Object System.Drawing.Size(420, $(if ($Tekrar) { 210 } else { 160 }))
    $f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.TopMost = $true
    $f.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = 'Sifre (en az 8 karakter):'; $l1.SetBounds(12, 14, 380, 20)
    $t1 = New-Object System.Windows.Forms.TextBox; $t1.UseSystemPasswordChar = $true; $t1.SetBounds(12, 36, 380, 24)
    $f.Controls.AddRange(@($l1, $t1))
    $y = 72
    $t2 = $null
    if ($Tekrar) {
        $l2 = New-Object System.Windows.Forms.Label; $l2.Text = 'Sifre (tekrar):'; $l2.SetBounds(12, 68, 380, 20)
        $t2 = New-Object System.Windows.Forms.TextBox; $t2.UseSystemPasswordChar = $true; $t2.SetBounds(12, 90, 380, 24)
        $f.Controls.AddRange(@($l2, $t2)); $y = 126
    }
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Tamam'; $ok.DialogResult = 'OK'; $ok.SetBounds(216, $y, 85, 28)
    $ip = New-Object System.Windows.Forms.Button; $ip.Text = 'Vazgec'; $ip.DialogResult = 'Cancel'; $ip.SetBounds(307, $y, 85, 28)
    $f.Controls.AddRange(@($ok, $ip)); $f.AcceptButton = $ok; $f.CancelButton = $ip
    while ($true) {
        if ($f.ShowDialog() -ne 'OK') { $f.Dispose(); return $null }
        $s = $t1.Text
        if ($s.Length -lt 8) { [System.Windows.Forms.MessageBox]::Show('Sifre en az 8 karakter olmali.', 'Anahtar aktarma') | Out-Null; continue }
        if ($Tekrar -and $s -cne $t2.Text) { [System.Windows.Forms.MessageBox]::Show('Iki sifre ayni degil.', 'Anahtar aktarma') | Out-Null; continue }
        $f.Dispose(); return $s
    }
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Anahtarlari baska bilgisayara aktar'
$form.Size = New-Object System.Drawing.Size(560, 330)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false; $form.TopMost = $true
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$bilgi = New-Object System.Windows.Forms.Label
$bilgi.Text = "Eski bilgisayarda: 'Disa aktar' ile API anahtarlarini ve GitHub hesaplarini sifreli tek bir dosyaya kaydet.`r`nYeni bilgisayarda: 'Ice aktar' ile o dosyayi ve ayni sifreyi ver; anahtarlar kendiliginden tanimlanir, kurulum bir daha sormaz.`r`n`r`nDosya senin sifrenle sifrelenir; sifre olmadan acilamaz. Aktardiktan sonra dosyayi sil, kimseyle paylasma. Mac'teki Repo Kurulum da ayni dosyayi okur."
$bilgi.SetBounds(14, 12, 520, 110)
$bDisa = New-Object System.Windows.Forms.Button; $bDisa.Text = 'Disa aktar (bu bilgisayardan)'; $bDisa.SetBounds(14, 130, 250, 36)
$bIce = New-Object System.Windows.Forms.Button; $bIce.Text = 'Ice aktar (dosyadan)'; $bIce.SetBounds(282, 130, 250, 36)
$durum = New-Object System.Windows.Forms.TextBox; $durum.Multiline = $true; $durum.ReadOnly = $true; $durum.ScrollBars = 'Vertical'; $durum.SetBounds(14, 176, 518, 100)
$bDisa.add_Click({
    $kd = New-Object System.Windows.Forms.SaveFileDialog
    $kd.Filter = 'Repo Kurulum anahtar dosyasi (*.rka)|*.rka'; $kd.FileName = 'repokurulum-anahtarlar.rka'
    $kd.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    if ($kd.ShowDialog() -ne 'OK') { return }
    $s = Read-Sifre 'Dosya sifresi belirle' $true
    if (-not $s) { return }
    $form.UseWaitCursor = $true; [System.Windows.Forms.Application]::DoEvents()
    try { $a = Export-Anahtarlar $kd.FileName $s; $durum.Text = "Kaydedildi: $($kd.FileName)`r`n$($a.Count) anahtar: $($a -join ', ')`r`nBu dosyayi yeni bilgisayara (USB, e-posta ile kendine) tasi ve orada 'Ice aktar' de." }
    catch { $durum.Text = 'HATA: ' + $_.Exception.Message }
    $form.UseWaitCursor = $false
})
$bIce.add_Click({
    $ad = New-Object System.Windows.Forms.OpenFileDialog
    $ad.Filter = 'Repo Kurulum anahtar dosyasi (*.rka)|*.rka|Tum dosyalar|*.*'
    $ad.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    if ($ad.ShowDialog() -ne 'OK') { return }
    $s = Read-Sifre 'Dosya sifresi' $false
    if (-not $s) { return }
    $form.UseWaitCursor = $true; [System.Windows.Forms.Application]::DoEvents()
    try { $a = Import-Anahtarlar $ad.FileName $s; $durum.Text = "$($a.Count) anahtar tanimlandi: $($a -join ', ')`r`nSimdi Repo Kurulum'da 'Durumu Yenile'ye bas, bilesenleri sec ve 'Secilenleri Kur'a bas; anahtar sorulmaz. Acik Claude pencerelerini yeniden ac.`r`nDosyayi artik silebilirsin." }
    catch { $durum.Text = 'HATA: ' + $_.Exception.Message }
    $form.UseWaitCursor = $false
})
$form.Controls.AddRange(@($bilgi, $bDisa, $bIce, $durum))
if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') { $form.add_Shown({ [Console]::WriteLine('AKTAR_ARAYUZ_OK'); $form.Close() }) }
[void]$form.ShowDialog()
