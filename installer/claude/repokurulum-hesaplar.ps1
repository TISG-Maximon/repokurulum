# repokurulum
param(
    [string]$Giris,
    [string]$Eposta
)
$Betik = $PSCommandPath
$GirisAd = $Giris
$GirisEposta = $Eposta
$gecis = Join-Path (Split-Path $Betik) 'repokurulum-gecis.ps1'
. $gecis
$ErrorActionPreference = 'SilentlyContinue'
$HesapBetik = Join-Path (Split-Path $Betik) 'repokurulum-hesap.ps1'

function Get-ProfilYolu([string]$Ad) { if ($Ad -eq 'ana') { return (Join-Path $env:USERPROFILE '.claude') } return (Join-Path $HesapKok $Ad) }
function Test-Eposta([string]$s) { return ($s -match '^[A-Za-z0-9._+-]{1,64}@[A-Za-z0-9.-]{1,120}\.[A-Za-z]{2,20}$') }
function Get-Duz([string]$s) {
    $t = $s.Trim().ToLower()
    foreach ($c in @(@(0x00E7, 'c'), @(0x011F, 'g'), @(0x0131, 'i'), @(0x00F6, 'o'), @(0x015F, 's'), @(0x00FC, 'u'), @(0x0307, ''))) { $t = $t.Replace([string][char]$c[0], $c[1]) }
    return (($t -replace '[^a-z0-9_-]+', '-').Trim('-'))
}
function Get-TumHesaplar {
    $adlar = @('ana')
    if (Test-Path -LiteralPath $HesapKok) { $adlar += @(Get-ChildItem -LiteralPath $HesapKok -Directory | ForEach-Object { $_.Name } | Sort-Object) }
    $l = @()
    foreach ($a in $adlar) {
        if (-not (Test-Ad $a)) { continue }
        $var = Test-Path -LiteralPath (Join-Path (Get-ProfilYolu $a) '.credentials.json')
        $e = ''; if ($var) { $e = Get-Eposta $a }
        $l += [pscustomobject]@{ Ad = $a; Bagli = $var; Eposta = $e; Durum = 'Giris yapilmamis' }
    }
    foreach ($h in $l) {
        if (-not $h.Bagli) { continue }
        $h.Durum = 'Bagli'
        if ($h.Eposta) { $ayni = @($l | Where-Object { $_.Bagli -and $_.Ad -ne $h.Ad -and $_.Eposta -eq $h.Eposta }); if ($ayni.Count) { $h.Durum = 'AYNI HESAP: ' + $ayni[0].Ad } }
    }
    return @($l)
}
function Set-HesapOrtami([string]$Ad) {
    if ($Ad -eq 'ana') { Remove-Item Env:\CLAUDE_CONFIG_DIR; return $true }
    $p = [string](@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $HesapBetik -Ad $Ad) | Where-Object { $_ } | Select-Object -Last 1)
    if (-not $p) { return $false }
    $env:CLAUDE_CONFIG_DIR = $p
    return $true
}

if ($GirisAd) {
    try { $Host.UI.RawUI.WindowTitle = 'Claude hesabi bagla - ' + $GirisAd } catch { }
    $env:PATH = $env:PATH + ';' + (Join-Path $env:USERPROFILE '.local\bin') + ';' + (Join-Path $env:APPDATA 'npm')
    if (-not (Test-Ad $GirisAd) -or -not (Set-HesapOrtami $GirisAd)) { Write-Host '  [HATA] Hesap hazirlanamadi.' -ForegroundColor Red; [void](Read-Host '  Enter'); exit 1 }
    Write-Host ''
    Write-Host ('  Hesap: ' + $GirisAd) -ForegroundColor Cyan
    Write-Host '  Tarayici aciliyor. BU HESABIN e-postasiyla giris yap.'
    Write-Host '  Tarayicida baska bir Claude hesabi aciksa once ondan cik (claude.ai > sol alt > Cikis yap) ya da adresi gizli pencereye yapistir.' -ForegroundColor Yellow
    Write-Host ''
    $arg = @('auth', 'login', '--claudeai')
    if (Test-Eposta $GirisEposta) { $arg += @('--email', $GirisEposta) }
    & claude @arg
    $kod = $LASTEXITCODE
    $h = @(Get-TumHesaplar | Where-Object { $_.Ad -eq $GirisAd })[0]
    Write-Host ''
    if ($kod -ne 0 -or -not $h -or -not $h.Bagli) { Write-Host '  Giris tamamlanmadi. Yukaridaki yazinin ekran goruntusunu gonder.' -ForegroundColor Red; [void](Read-Host '  Kapatmak icin Enter'); exit 1 }
    if ($h.Durum -like 'AYNI HESAP*') { Write-Host ('  DIKKAT: Bu, ' + $h.Durum.Substring(12) + ' ile ayni Claude hesabi. Farkli bir hesap baglamak icin tarayicida cikis yapip yeniden dene.') -ForegroundColor Yellow; [void](Read-Host '  Kapatmak icin Enter'); exit 1 }
    Write-Host ('  Baglandi: ' + $h.Eposta) -ForegroundColor Green
    $term = Join-Path (Split-Path $Betik) 'repokurulum-terminal.ps1'
    if (Test-Path -LiteralPath $term) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $term | Out-Null }
    Start-Sleep -Seconds 2
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$f = New-Object System.Windows.Forms.Form
$f.Text = 'Claude hesaplari'
$f.ClientSize = New-Object System.Drawing.Size(860, 420)
$f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false
$f.BackColor = [System.Drawing.Color]::FromArgb(246, 247, 249)
$f.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$bas = New-Object System.Windows.Forms.Label; $bas.SetBounds(18, 14, 820, 26); $bas.Text = 'Claude hesaplarin'; $bas.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 13)
$ac = New-Object System.Windows.Forms.Label; $ac.SetBounds(18, 42, 824, 38); $ac.ForeColor = [System.Drawing.Color]::DimGray
$ac.Text = 'Bagladigin hesaplar Claude icindeki /gecis menusunde gorunur. Yalniz kendi hesaplarini bagla. Kalan hak, o hesabin son kullanimindaki kayittir.'
$lv = New-Object System.Windows.Forms.ListView
$lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false; $lv.SetBounds(18, 84, 824, 170)
foreach ($s in @(@('Hesap', 120), @('E-posta', 240), @('Durum', 160), @('5 saatlik kalan', 150), @('Haftalik kalan', 150))) { [void]$lv.Columns.Add($s[0], $s[1]) }
$e1 = New-Object System.Windows.Forms.Label; $e1.SetBounds(18, 270, 250, 20); $e1.Text = 'Yeni hesabin kisa adi (orn. ucuncu):'
$tAd = New-Object System.Windows.Forms.TextBox; $tAd.SetBounds(18, 292, 250, 26); $tAd.MaxLength = 40
$e2 = New-Object System.Windows.Forms.Label; $e2.SetBounds(284, 270, 300, 20); $e2.Text = 'Claude e-postasi (istege bagli):'
$tEp = New-Object System.Windows.Forms.TextBox; $tEp.SetBounds(284, 292, 300, 26)
$bBag = New-Object System.Windows.Forms.Button; $bBag.SetBounds(600, 288, 242, 34); $bBag.Text = 'Claude Hesabi Bagla'; $bBag.FlatStyle = 'Flat'; $bBag.BackColor = [System.Drawing.Color]::FromArgb(217, 119, 87); $bBag.ForeColor = [System.Drawing.Color]::White; $bBag.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
$bYen = New-Object System.Windows.Forms.Button; $bYen.SetBounds(18, 334, 200, 32); $bYen.Text = 'Secilene yeniden giris'; $bYen.FlatStyle = 'Flat'; $bYen.BackColor = [System.Drawing.Color]::White
$bCik = New-Object System.Windows.Forms.Button; $bCik.SetBounds(226, 334, 200, 32); $bCik.Text = 'Secilenden cikis yap'; $bCik.FlatStyle = 'Flat'; $bCik.BackColor = [System.Drawing.Color]::White
$bKap = New-Object System.Windows.Forms.Button; $bKap.SetBounds(742, 334, 100, 32); $bKap.Text = 'Kapat'; $bKap.FlatStyle = 'Flat'; $bKap.BackColor = [System.Drawing.Color]::White; $bKap.DialogResult = 'Cancel'
$dur = New-Object System.Windows.Forms.Label; $dur.SetBounds(18, 378, 824, 34)
$script:SonGorunum = ''
$script:GirisSureci = $null
function Update-Liste {
    $l = @(Get-TumHesaplar)
    $gorunum = (@($l | ForEach-Object { $_.Ad + '|' + $_.Eposta + '|' + $_.Durum }) -join ';')
    if ($gorunum -ceq $script:SonGorunum) { return }
    $script:SonGorunum = $gorunum
    $secili = ''; if ($lv.SelectedItems.Count) { $secili = [string]$lv.SelectedItems[0].Text }
    $lv.BeginUpdate(); $lv.Items.Clear()
    foreach ($h in $l) {
        $it = New-Object System.Windows.Forms.ListViewItem([string]$h.Ad)
        [void]$it.SubItems.Add([string]$h.Eposta); [void]$it.SubItems.Add([string]$h.Durum)
        $b = ''; $w = ''; if ($h.Bagli) { $b = (Get-Pencere $h.Ad 'five_hour').Metin; $w = (Get-Pencere $h.Ad 'seven_day').Metin }
        [void]$it.SubItems.Add([string]$b); [void]$it.SubItems.Add([string]$w)
        if ($h.Durum -eq 'Bagli') { $it.ForeColor = [System.Drawing.Color]::FromArgb(26, 127, 55) } elseif ($h.Bagli) { $it.ForeColor = [System.Drawing.Color]::FromArgb(180, 90, 0) } else { $it.ForeColor = [System.Drawing.Color]::Gray }
        if ($h.Ad -eq $secili) { $it.Selected = $true }
        [void]$lv.Items.Add($it)
    }
    $lv.EndUpdate()
}
function Start-Giris([string]$Ad, [string]$Mail) {
    if ($script:GirisSureci -and -not $script:GirisSureci.HasExited) { $dur.Text = 'Zaten acik bir giris penceresi var; once onu tamamla.'; return }
    $a = '-NoProfile -ExecutionPolicy Bypass -File "' + $Betik + '" -Giris ' + $Ad
    if (Test-Eposta $Mail) { $a += ' -Eposta ' + $Mail }
    if ($TestMi) { [Console]::Out.WriteLine('GIRIS_KOMUT ' + $a); return }
    $script:GirisSureci = Start-Process -FilePath 'powershell.exe' -ArgumentList $a -PassThru
    $dur.Text = "'" + $Ad + "' icin giris penceresi ve tarayici acildi. Giris bitince liste kendiliginden yenilenir."
}
$bBag.add_Click({
    $ad = Get-Duz $tAd.Text
    if (-not (Test-Ad $ad) -or $ad -eq 'gecis' -or $ad -eq 'glm') { $dur.Text = 'Kisa bir ad yaz (harf ve rakam), ornegin: ucuncu'; return }
    $m = $tEp.Text.Trim()
    if ($m -and -not (Test-Eposta $m)) { $dur.Text = 'E-posta gecersiz gorunuyor. Duzelt ya da bos birak.'; return }
    $var = @(Get-TumHesaplar | Where-Object { $_.Ad -eq $ad -and $_.Bagli })
    if ($var.Count) { $dur.Text = "'" + $ad + "' adinda bagli bir hesap var. Baska ad yaz ya da listeden secip 'Secilene yeniden giris'e bas."; return }
    Start-Giris $ad $m
})
$bYen.add_Click({ if (-not $lv.SelectedItems.Count) { $dur.Text = 'Listeden bir hesap sec.'; return }; Start-Giris ([string]$lv.SelectedItems[0].Text) ([string]$lv.SelectedItems[0].SubItems[1].Text) })
$bCik.add_Click({
    if (-not $lv.SelectedItems.Count) { $dur.Text = 'Listeden bir hesap sec.'; return }
    $ad = [string]$lv.SelectedItems[0].Text
    if ($ad -eq 'ana') { $dur.Text = "'ana' varsayilan hesaptir; cikis icin Claude icinde /logout yaz."; return }
    if ([System.Windows.Forms.MessageBox]::Show("'$ad' hesabindan bu bilgisayarda cikis yapilsin mi?`r`nKonusmalarin ve dosyalarin silinmez.", 'Claude hesaplari', 'YesNo', 'Question') -ne 'Yes') { return }
    $dur.Text = 'Cikis yapiliyor...'; $f.Refresh()
    $psi = New-Object System.Diagnostics.ProcessStartInfo('cmd.exe', '/c claude auth logout')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.EnvironmentVariables['CLAUDE_CONFIG_DIR'] = (Get-ProfilYolu $ad)
    $p = [System.Diagnostics.Process]::Start($psi)
    if (-not $p.WaitForExit(30000)) { try { & taskkill.exe /T /F /PID $p.Id 2>&1 | Out-Null } catch { }; $dur.Text = 'Cikis komutu 30 saniyede bitmedi; tekrar dene.'; return }
    Update-Liste
    if (Test-Path -LiteralPath (Join-Path (Get-ProfilYolu $ad) '.credentials.json')) { $dur.Text = 'Cikis yapilamadi.' } else { $dur.Text = "'" + $ad + "' hesabindan cikis yapildi." }
})
$f.Controls.AddRange(@($bas, $ac, $lv, $e1, $tAd, $e2, $tEp, $bBag, $bYen, $bCik, $bKap, $dur))
$f.CancelButton = $bKap
$zam = New-Object System.Windows.Forms.Timer; $zam.Interval = 2000
$zam.add_Tick({
    Update-Liste
    if ($script:GirisSureci -and $script:GirisSureci.HasExited) {
        if ($script:GirisSureci.ExitCode -eq 0) { $dur.Text = 'Hesap baglandi. Claude icinde /gecis yazinca listede gorunur.'; $tAd.Text = ''; $tEp.Text = '' } else { $dur.Text = 'Giris tamamlanmadi; tekrar deneyebilirsin.' }
        $script:GirisSureci = $null
    }
})
$f.add_Shown({
    $f.Activate(); Update-Liste; $zam.Start()
    if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') {
        foreach ($it in $lv.Items) { [Console]::Out.WriteLine('HESAP ' + $it.Text + '|' + $it.SubItems[1].Text + '|' + $it.SubItems[2].Text) }
        $tAd.Text = [string][char]0x00DC + [char]0x00E7 + [char]0x00FC + 'nc' + [char]0x00FC + ' Hesap'; $tEp.Text = 'deneme@example.com'; $bBag.PerformClick()
        if ($env:REPOKURULUM_EKRAN) { $f.Refresh(); $r = New-Object System.Drawing.Bitmap($f.Width, $f.Height); $f.DrawToBitmap($r, (New-Object System.Drawing.Rectangle(0, 0, $f.Width, $f.Height))); $r.Save($env:REPOKURULUM_EKRAN); $r.Dispose() }
        [Console]::Out.WriteLine('HESAP_PENCERE_OK'); $f.Close()
    }
})
[void]$f.ShowDialog()
$zam.Dispose(); $f.Dispose()
exit 0
