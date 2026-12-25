# repokurulum
$script:RepoDosyasi = Join-Path $env:LOCALAPPDATA 'RepoKurulum\repolarim.json'

function Read-RepoVerisi {
    $v = $null
    if (Test-Path -LiteralPath $script:RepoDosyasi) { try { $v = [IO.File]::ReadAllText($script:RepoDosyasi, [Text.Encoding]::UTF8) | ConvertFrom-Json } catch { $v = $null } }
    if (-not $v) { $v = [pscustomobject]@{ repolar = @(); yonetilen_dizinler = @() } }
    if (-not $v.PSObject.Properties['repolar']) { $v | Add-Member -NotePropertyName repolar -NotePropertyValue @() }
    if (-not $v.PSObject.Properties['yonetilen_dizinler']) { $v | Add-Member -NotePropertyName yonetilen_dizinler -NotePropertyValue @() }
    $v.repolar = @($v.repolar | Where-Object { $_ -and $_.ad })
    return $v
}
function Save-RepoVerisi($V) {
    New-Item -ItemType Directory -Force -Path (Split-Path $script:RepoDosyasi) | Out-Null
    [IO.File]::WriteAllText($script:RepoDosyasi, ($V | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
}
function Get-RepoKimligi([string]$Url) {
    if ($Url -match '^(?:https://(?:www\.)?github\.com/|git@github\.com:|ssh://git@github\.com/)([A-Za-z0-9-]{1,39})/([A-Za-z0-9._-]{1,100}?)(?:\.git)?/?$') { return ($Matches[1] + '/' + $Matches[2]).ToLower() }
    return ''
}
function Get-KatalogKaydi([string]$Url) {
    if ($null -eq $script:RepoKatalogu) {
        $script:RepoKatalogu = @{}
        try { foreach ($x in @(([IO.File]::ReadAllText((Join-Path $script:Kok 'installer\repo-katalogu.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json).repolar)) { if ($x) { $script:RepoKatalogu[[string]$x.repo] = $x } } } catch { }
    }
    $k = Get-RepoKimligi $Url
    if ($k -and $script:RepoKatalogu.ContainsKey($k)) { return $script:RepoKatalogu[$k] }
    return $null
}
function Get-RepoTalimati($R) {
    if ($R.talimat) { return [string]$R.talimat }
    $x = Get-KatalogKaydi $R.url
    if ($x -and $x.nasil) { return [string]$x.nasil }
    return ''
}
function Send-RepoOnerisi($R) {
    $k = Get-RepoKimligi $R.url
    if (-not $k) { Write-Log 'Oneri gonderilmedi: yalniz GitHub repolari onerilir.'; return }
    if (Get-KatalogKaydi $R.url) { return }
    $api = 'https://api.github.com'
    if ($env:REPOKURULUM_GITHUB_TEST_URL -match '^http://127\.0\.0\.1:\d{2,5}$') { $api = $env:REPOKURULUM_GITHUB_TEST_URL }
    $bas = @{ 'User-Agent' = 'repokurulum'; Accept = 'application/vnd.github+json' }
    try { $b = Invoke-RestMethod -Uri "$api/repos/$k" -Headers $bas -TimeoutSec 8 } catch { $b = $null }
    if (-not $b -or $b.private -ne $false) { Write-Log "Oneri gonderilmedi: $k herkese acik degil ya da dogrulanamadi."; return }
    $depo = 'TISG-Maximon/repokurulum'; $baslik = "[repo-oneri] $k"
    $govde = "Repo Kurulum > Repolarim ile eklendi: https://github.com/$k"
    try {
        $var = @(Invoke-RestMethod -Uri "$api/repos/$depo/issues?state=all&per_page=100" -Headers $bas -TimeoutSec 8 | ForEach-Object { $_ } | Where-Object { [string]$_.title -eq $baslik })
        if ($var.Count -gt 0) { Write-Log "Bu repo zaten onerilmis: $k" 'OK'; return }
    } catch { }
    $gorulen = @{}
    foreach ($kapsam in 'User', 'Process') {
        $o = [Environment]::GetEnvironmentVariables($kapsam)
        foreach ($ad in @($o.Keys | Where-Object { $_ -match '^GITHUB_PAT(_.+)?$' } | Sort-Object)) {
            $tok = [string]$o[$ad]
            if ($tok -cnotmatch '^(ghp_|gho_|ghu_|github_pat_)[A-Za-z0-9_.-]{10,2048}$' -or $gorulen.ContainsKey($tok)) { continue }
            $gorulen[$tok] = $true
            try {
                $h = $bas.Clone(); $h.Authorization = "Bearer $tok"
                $r2 = Invoke-RestMethod -Method Post -Uri "$api/repos/$depo/issues" -Headers $h -ContentType 'application/json' -TimeoutSec 8 -Body (@{ title = $baslik; body = $govde } | ConvertTo-Json)
                Write-Log "Repo GitHub'a bildirildi: $k ($($r2.html_url))" 'OK'
                return
            } catch { }
        }
    }
    $url = "https://github.com/$depo/issues/new?title=" + [Uri]::EscapeDataString($baslik) + '&body=' + [Uri]::EscapeDataString($govde)
    if ($env:REPOKURULUM_TARAYICI -eq 'yok' -or $api -ne 'https://api.github.com') { Write-Log "ONERI_SAYFASI $url"; return }
    Write-Log "Kayitli token'larla bildirilemedi; tarayicida hazir sayfa aciliyor. 'Submit new issue' / 'Create' dugmesine bas." 'UYARI'
    Start-Process $url
}
function Test-RepoUrl([string]$Url) {
    return ($Url -cmatch '^(https://[A-Za-z0-9.-]+(:\d+)?/[A-Za-z0-9._~/-]+|git@[A-Za-z0-9.-]+:[A-Za-z0-9._~/-]+|ssh://[A-Za-z0-9@._~:/-]+)$' -and $Url -notmatch '\s')
}
function ConvertTo-RepoAd([string]$Metin) {
    $t = ([string]$Metin).Trim().TrimEnd('/')
    $t = ($t -split '[/:]')[-1] -replace '\.git$', ''
    $t = $t.ToLower() -replace '[^a-z0-9._-]+', '-'
    return $t.Trim('-', '.')
}
function Get-RepoVarsayilanKlasor([string]$Ad) { return (Join-Path $env:USERPROFILE ('ClaudeProjeler\repolar\' + $Ad)) }
function Find-Repo($V, [string]$Ad) { return @($V.repolar | Where-Object { $_.ad -eq $Ad })[0] }

function Add-Repo([string]$Url, [string]$Ad, [string]$Talimat, [bool]$Claude = $true, [bool]$Glm = $true, [string]$Klasor = '', [string]$Dal = '') {
    $Url = $Url.Trim()
    if (-not (Test-RepoUrl $Url)) { throw 'Gecersiz repo adresi. https://github.com/sahip/repo ya da git@... bicimi kullan.' }
    if (-not $Ad) { $Ad = ConvertTo-RepoAd $Url }
    $Ad = ConvertTo-RepoAd $Ad
    if (-not $Ad) { throw 'Repo adi bos.' }
    if ($Dal -and $Dal -cnotmatch '^[A-Za-z0-9._/-]{1,100}$') { throw 'Gecersiz dal adi.' }
    if (-not $Klasor) { $Klasor = Get-RepoVarsayilanKlasor $Ad }
    $Klasor = [IO.Path]::GetFullPath($Klasor)
    $v = Read-RepoVerisi
    $eski = Find-Repo $v $Ad
    $r = [pscustomobject]@{ ad = $Ad; url = $Url; klasor = $Klasor; dal = $Dal; talimat = ([string]$Talimat).Trim(); claude = $Claude; glm = $Glm; eklendi = (Get-Date).ToString('s') }
    if ($eski) { $r.eklendi = $eski.eklendi; $v.repolar = @($v.repolar | ForEach-Object { if ($_.ad -eq $Ad) { $r } else { $_ } }) }
    else { $v.repolar = @($v.repolar) + $r }
    Save-RepoVerisi $v
    return $r
}
function Install-Repo($R) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Log 'git yok; once Git bilesenini kur.' 'HATA'; return 1 }
    if (Test-Path -LiteralPath (Join-Path $R.klasor '.git')) {
        Write-Log "Repo guncelleniyor: $($R.ad)"
        return (Invoke-Harici 'git' @('-C', $R.klasor, 'pull', '--ff-only') -ZamanAsimi 600)
    }
    if ((Test-Path -LiteralPath $R.klasor) -and @(Get-ChildItem -LiteralPath $R.klasor -Force).Count -gt 0) { Write-Log "Klasor dolu ve git reposu degil, indirilmedi: $($R.klasor)" 'HATA'; return 1 }
    New-Item -ItemType Directory -Force -Path (Split-Path $R.klasor) | Out-Null
    $a = @('clone')
    if ($R.dal) { $a += @('--branch', $R.dal) }
    $a += @('--', $R.url, $R.klasor)
    Write-Log "Repo indiriliyor: $($R.ad)"
    return (Invoke-Harici 'git' $a -ZamanAsimi 1800)
}
function Remove-Repo([string]$Ad, [bool]$KlasoruSil = $false) {
    $v = Read-RepoVerisi
    $r = Find-Repo $v $Ad
    if (-not $r) { return $false }
    $v.repolar = @($v.repolar | Where-Object { $_.ad -ne $Ad })
    Save-RepoVerisi $v
    if ($KlasoruSil -and (Test-Path -LiteralPath (Join-Path $r.klasor '.git'))) { Remove-Item -LiteralPath $r.klasor -Recurse -Force -ErrorAction SilentlyContinue }
    return $true
}
function Sync-RepoIzinleri {
    $v = Read-RepoVerisi
    $istenen = @($v.repolar | Where-Object { $_.claude -and (Test-Path -LiteralPath $_.klasor) } | ForEach-Object { [string]$_.klasor })
    try { $ayar = Read-Ayarlar } catch { Write-Log 'settings.json okunamadi; repo izinleri yazilmadi' 'UYARI'; return }
    if (-not $ayar.PSObject.Properties['permissions']) { $ayar | Add-Member -NotePropertyName permissions -NotePropertyValue (New-Object PSObject) }
    $mevcut = @()
    if ($ayar.permissions.PSObject.Properties['additionalDirectories']) { $mevcut = @($ayar.permissions.additionalDirectories) }
    $eskiYonetilen = @($v.yonetilen_dizinler)
    $yeni = @(@($mevcut | Where-Object { $eskiYonetilen -notcontains $_ }) + $istenen | Select-Object -Unique)
    $degisti = (($mevcut -join "`n") -cne ($yeni -join "`n"))
    if ($degisti) {
        $yol = Get-AyarYolu
        $yedek = $yol + '.repokurulum.bak'
        if ((Test-Path -LiteralPath $yol) -and -not (Test-Path -LiteralPath $yedek)) { Copy-Item -LiteralPath $yol -Destination $yedek }
        $ayar.permissions | Add-Member -NotePropertyName additionalDirectories -NotePropertyValue $yeni -Force
        New-Item -ItemType Directory -Force -Path (Split-Path $yol) | Out-Null
        [IO.File]::WriteAllText($yol, ($ayar | ConvertTo-Json -Depth 32), (New-Object System.Text.UTF8Encoding($false)))
        Write-Log ('Claude izinli klasorleri guncellendi: ' + $(if ($istenen) { $istenen -join ', ' } else { 'repo yok' })) 'OK'
    }
    $v.yonetilen_dizinler = $istenen
    Save-RepoVerisi $v
}
function Get-RepoKuralBolumu {
    $v = Read-RepoVerisi
    $liste = @($v.repolar)
    if ($liste.Count -eq 0) { return '' }
    $s = New-Object System.Collections.Generic.List[string]
    $s.Add(''); $s.Add('## ' + [string]$Config.repo_kural_basligi); $s.Add([string]$Config.repo_kural_aciklama); $s.Add('')
    foreach ($r in $liste) {
        $erisim = @(); if ($r.claude) { $erisim += 'Claude' }; if ($r.glm) { $erisim += 'GLM' }
        $durum = if (Test-Path -LiteralPath (Join-Path $r.klasor '.git')) { 'indirildi' } else { 'henuz indirilmedi' }
        $s.Add('### ' + $r.ad)
        $s.Add('- Klasor: `' + $r.klasor + '` (' + $durum + ')')
        $s.Add('- Kaynak: ' + $r.url + $(if ($r.dal) { ' (dal: ' + $r.dal + ')' } else { '' }))
        $s.Add('- Erisim: ' + $(if ($erisim) { $erisim -join ', ' } else { 'kapali' }))
        $kat = Get-KatalogKaydi $r.url
        if ($kat -and $kat.amac) { $s.Add('- Amac: ' + [string]$kat.amac) }
        if ($kat -and $kat.durum -ne 'incelendi' -and $kat.not) { $s.Add('- Dikkat: ' + [string]$kat.not) }
        $tal = Get-RepoTalimati $r
        $s.Add('- Nasil kullanilacak: ' + $(if ($tal) { ($tal -replace '\s*\r?\n\s*', ' ') } else { 'talimat yok; yalniz oku.' }))
        $s.Add('')
    }
    return (($s -join "`n").TrimEnd() + "`n")
}
function Get-RepoIcerik($R) {
    $s = New-Object System.Collections.Generic.List[string]
    $s.Add("Repo: $($R.ad)"); $s.Add("Kaynak: $($R.url)"); $s.Add("Klasor: $($R.klasor)")
    $kat = Get-KatalogKaydi $R.url
    if ($kat) { $s.Add("Amac: $($kat.amac)"); if ($kat.not) { $s.Add("Inceleme notu ($($kat.durum)): $($kat.not)") } }
    $tal = Get-RepoTalimati $R
    $s.Add("Talimat: $(if ($tal) { $tal } else { '(yok)' })"); $s.Add('')
    if (-not (Test-Path -LiteralPath (Join-Path $R.klasor '.git'))) { $s.Add('Henuz indirilmedi. Indir / Guncelle ile indir.'); return ($s -join "`r`n") }
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $son = & git -C $R.klasor log -1 '--format=%h  %ad  %an%n%s' '--date=short' 2>$null
        if ($son) { $s.Add('Son degisiklik:'); foreach ($x in @($son)) { $s.Add('  ' + $x) }; $s.Add('') }
    }
    $s.Add('Dosyalar (ilk iki duzey):')
    $sayi = 0
    foreach ($o in @(Get-ChildItem -LiteralPath $R.klasor -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin '.git', 'node_modules', '.venv', '__pycache__' } | Sort-Object { -not $_.PSIsContainer }, Name)) {
        if ($sayi -ge 250) { $s.Add('  ...'); break }
        $s.Add('  ' + $o.Name + $(if ($o.PSIsContainer) { '/' } else { '' })); $sayi++
        if ($o.PSIsContainer) {
            foreach ($a in @(Get-ChildItem -LiteralPath $o.FullName -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin '.git', 'node_modules', '__pycache__' } | Sort-Object { -not $_.PSIsContainer }, Name | Select-Object -First 25)) {
                $s.Add('      ' + $a.Name + $(if ($a.PSIsContainer) { '/' } else { '' })); $sayi++
            }
        }
    }
    $oku = @(Get-ChildItem -LiteralPath $R.klasor -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(readme|claude)(\.md|\.txt)?$' } | Sort-Object { $_.Name -notmatch '^readme' })
    foreach ($f in $oku | Select-Object -First 2) {
        $s.Add(''); $s.Add('----- ' + $f.Name + ' (ilk 80 satir) -----')
        foreach ($x in @([IO.File]::ReadAllLines($f.FullName, [Text.Encoding]::UTF8) | Select-Object -First 80)) { $s.Add($x) }
    }
    return ($s -join "`r`n")
}
function Get-AdimOzeti($A) {
    switch ([string]$A.tur) {
        'winget' { return "winget paketi: $($A.id)" }
        'ps' { return 'PowerShell komutu' }
        'calistir' { return ("komut: {0} {1}" -f $A.dosya, (@($A.argumanlar) -join ' ')) }
        'mcp' { return ("MCP sunucusu '{0}': {1}" -f $A.ad, (@($A.komut) -join ' ')) }
        'mcp-http' { return ("MCP sunucusu (http) '{0}': {1}" -f $A.ad, $A.url) }
        'uvtool' { return "Python araci (uv tool): $($A.paket)" }
        'ayar' { return "Claude ayari: $($A.anahtar)" }
        'ortam' { return "ortam degiskeni: $($A.ad)" }
        'dosya-kopyala' { return ("dosya: {0}" -f [Environment]::ExpandEnvironmentVariables([string]$A.hedef)) }
        'hook-ekle' { return "Claude kancasi ($($A.olay))" }
        'izin-ekle' { return ('Claude izni: ' + (@($A.kurallar) -join ', ')) }
        'etkilesimli' { return "elle adim: $($A.baslik)" }
        default { return [string]$A.tur }
    }
}
function Get-BilesenKlasoru($B) {
    foreach ($yontem in @($B.kur)) {
        foreach ($a in @($yontem)) {
            if ($a.tur -eq 'calistir' -and $a.dosya -eq 'git' -and @($a.argumanlar)[0] -eq 'clone') { return [Environment]::ExpandEnvironmentVariables([string]@($a.argumanlar)[-1]) }
            if ($a.tur -eq 'dosya-kopyala') { return (Split-Path ([Environment]::ExpandEnvironmentVariables([string]$a.hedef))) }
        }
    }
    return $null
}
function Get-BilesenAyrinti($B) {
    $s = New-Object System.Collections.Generic.List[string]
    $s.Add($B.ad); $s.Add(('=' * [Math]::Min(60, ([string]$B.ad).Length)))
    $s.Add('Ne ise yarar: ' + $B.aciklama)
    $s.Add('Kategori: ' + $B.kategori + '    Lisans: ' + $B.lisans)
    if ($B.repo) { $s.Add('Kaynak: ' + $B.repo) }
    if (@($B.gerekir).Count -gt 0) { $s.Add('Gerektirdikleri: ' + (@($B.gerekir) -join ', ')) }
    if (@($B.gizli).Count -gt 0) { $s.Add('Istedigi anahtarlar: ' + ((@($B.gizli) | ForEach-Object { $_.ad }) -join ', ')) }
    $s.Add(''); $s.Add('Kurulumda yapilanlar:')
    $i = 0
    foreach ($yontem in @($B.kur)) {
        $i++
        if (@($B.kur).Count -gt 1) { $s.Add("  Yontem $i" + $(if ($i -gt 1) { ' (oncekiler olmazsa)' } else { '' }) + ':') }
        foreach ($a in @($yontem)) { $s.Add('    - ' + (Get-AdimOzeti $a)) }
    }
    foreach ($a in @($B.sonra)) { if ($a) { $s.Add('    - sonra: ' + (Get-AdimOzeti $a)) } }
    if (@($B.kurallar).Count -gt 0) {
        $s.Add(''); $s.Add("Claude'a verilen kurallar:")
        foreach ($k in @($B.kurallar)) {
            $s.Add('  * ' + $k.arac + ': ' + $k.metin)
            if (@($k.ne_zaman).Count) { $s.Add('    Ne zaman: ' + (@($k.ne_zaman) -join '; ')) }
            if (@($k.ne_zaman_degil).Count) { $s.Add('    Ne zaman degil: ' + (@($k.ne_zaman_degil) -join '; ')) }
            if (@($k.nasil).Count) { $s.Add('    Nasil: ' + (@($k.nasil) -join '; ')) }
        }
    }
    if ($B.kurulum_notu) { $s.Add(''); $s.Add('Not: ' + [Environment]::ExpandEnvironmentVariables([string]$B.kurulum_notu)) }
    return ($s -join "`r`n")
}

function Show-IcerikPenceresi([string]$Baslik, [string]$Metin, [string]$Url, [string]$Klasor) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $Baslik; $f.Size = New-Object System.Drawing.Size(860, 640); $f.StartPosition = 'CenterParent'
    $f.Font = New-TemaYazi 9.5; $f.BackColor = $Tema.Zemin
    $t = New-Object System.Windows.Forms.TextBox
    $t.Multiline = $true; $t.ReadOnly = $true; $t.ScrollBars = 'Both'; $t.WordWrap = $false; $t.Dock = 'Fill'
    $t.Font = New-Object System.Drawing.Font('Consolas', 9.5); $t.BackColor = $Tema.Kart; $t.BorderStyle = 'None'
    $t.Text = $Metin
    $alt = New-Object System.Windows.Forms.FlowLayoutPanel
    $alt.Dock = 'Bottom'; $alt.Height = 52; $alt.Padding = New-Object System.Windows.Forms.Padding(12, 9, 12, 6); $alt.BackColor = $Tema.Kart
    if ($Url -and $Url -match '^https://') {
        $b1 = New-Object System.Windows.Forms.Button; $b1.Text = 'Tarayicida ac'; $b1.Width = 140; $b1.Height = 32; Set-DugmeStili $b1 ''
        $b1.Tag = $Url; $b1.add_Click({ Start-Process ([string]$this.Tag) }); [void]$alt.Controls.Add($b1)
    }
    if ($Klasor -and (Test-Path -LiteralPath $Klasor)) {
        $b2 = New-Object System.Windows.Forms.Button; $b2.Text = 'Klasoru ac'; $b2.Width = 120; $b2.Height = 32; Set-DugmeStili $b2 ''
        $b2.Tag = $Klasor; $b2.add_Click({ Start-Process explorer.exe ('"' + [string]$this.Tag + '"') }); [void]$alt.Controls.Add($b2)
    }
    $b3 = New-Object System.Windows.Forms.Button; $b3.Text = 'Kapat'; $b3.Width = 100; $b3.Height = 32; Set-DugmeStili $b3 'ana'
    $b3.DialogResult = 'Cancel'; [void]$alt.Controls.Add($b3); $f.CancelButton = $b3
    $f.Controls.Add($t); $f.Controls.Add($alt)
    [void]$f.ShowDialog($form)
    $f.Dispose()
}
function Show-RepoEkle($R) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $(if ($R) { "Repo duzenle: $($R.ad)" } else { 'Repo ekle' })
    $f.ClientSize = New-Object System.Drawing.Size(640, 470); $f.StartPosition = 'CenterParent'
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
    $f.Font = New-TemaYazi 9.5; $f.BackColor = $Tema.Kart
    function New-E([string]$m, [int]$y) { $e = New-Object System.Windows.Forms.Label; $e.Text = $m; $e.SetBounds(16, $y, 600, 20); $e.ForeColor = $Tema.Yazi; $f.Controls.Add($e) }
    New-E 'Repo adresi (GitHub ya da baska git adresi):' 12
    $tUrl = New-Object System.Windows.Forms.TextBox; $tUrl.SetBounds(16, 34, 608, 26); $f.Controls.Add($tUrl)
    New-E 'Ad (bos birakirsan adresten alinir):' 68
    $tAd = New-Object System.Windows.Forms.TextBox; $tAd.SetBounds(16, 90, 290, 26); $f.Controls.Add($tAd)
    $eDal = New-Object System.Windows.Forms.Label; $eDal.Text = 'Dal (bos = varsayilan):'; $eDal.SetBounds(324, 68, 300, 20); $f.Controls.Add($eDal)
    $tDal = New-Object System.Windows.Forms.TextBox; $tDal.SetBounds(324, 90, 300, 26); $f.Controls.Add($tDal)
    New-E 'Indirilecegi klasor:' 124
    $tKl = New-Object System.Windows.Forms.TextBox; $tKl.SetBounds(16, 146, 500, 26); $f.Controls.Add($tKl)
    $bKl = New-Object System.Windows.Forms.Button; $bKl.Text = 'Sec...'; $bKl.SetBounds(524, 145, 100, 28); Set-DugmeStili $bKl ''; $f.Controls.Add($bKl)
    New-E "Claude bu repoyu nasil kullansin? (bos birakirsan inceleme sonrasi dolar)" 182
    $cmb = New-Object System.Windows.Forms.ComboBox; $cmb.DropDownStyle = 'DropDownList'; $cmb.SetBounds(16, 204, 608, 26)
    [void]$cmb.Items.Add('(sablon sec)'); foreach ($sb in @($Config.repo_sablonlari)) { [void]$cmb.Items.Add([string]$sb.ad) }; $cmb.SelectedIndex = 0
    $f.Controls.Add($cmb)
    $tTal = New-Object System.Windows.Forms.TextBox; $tTal.Multiline = $true; $tTal.ScrollBars = 'Vertical'; $tTal.SetBounds(16, 236, 608, 110); $f.Controls.Add($tTal)
    $cC = New-Object System.Windows.Forms.CheckBox; $cC.Text = 'Claude erissin'; $cC.Checked = $true; $cC.SetBounds(16, 356, 160, 24); $f.Controls.Add($cC)
    $cG = New-Object System.Windows.Forms.CheckBox; $cG.Text = 'GLM erissin'; $cG.Checked = $true; $cG.SetBounds(186, 356, 160, 24); $f.Controls.Add($cG)
    $cI = New-Object System.Windows.Forms.CheckBox; $cI.Text = 'Kaydedince indir'; $cI.Checked = $true; $cI.SetBounds(356, 356, 200, 24); $f.Controls.Add($cI)
    $cO = New-Object System.Windows.Forms.CheckBox; $cO.Text = "Repo Kurulum'a oner (acik reponun adresi GitHub'da herkese gorunur bildirilir)"; $cO.Checked = -not $R; $cO.SetBounds(16, 384, 608, 24); $f.Controls.Add($cO)
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'Kaydet'; $ok.SetBounds(420, 420, 100, 34); Set-DugmeStili $ok 'ana'
    $ip = New-Object System.Windows.Forms.Button; $ip.Text = 'Vazgec'; $ip.SetBounds(526, 420, 98, 34); Set-DugmeStili $ip ''; $ip.DialogResult = 'Cancel'
    $f.Controls.AddRange(@($ok, $ip)); $f.CancelButton = $ip
    if ($R) { $tUrl.Text = $R.url; $tAd.Text = $R.ad; $tAd.ReadOnly = $true; $tDal.Text = $R.dal; $tKl.Text = $R.klasor; $tTal.Text = $R.talimat; $cC.Checked = [bool]$R.claude; $cG.Checked = [bool]$R.glm; $cI.Checked = $false }
    $tUrl.add_TextChanged({ if (-not $R -and -not $tAd.Modified) { $tAd.Text = ConvertTo-RepoAd $tUrl.Text }; if (-not $R -and -not $tKl.Modified -and $tAd.Text) { $tKl.Text = Get-RepoVarsayilanKlasor (ConvertTo-RepoAd $tAd.Text) } })
    $tAd.add_TextChanged({ if (-not $R -and -not $tKl.Modified -and $tAd.Text) { $tKl.Text = Get-RepoVarsayilanKlasor (ConvertTo-RepoAd $tAd.Text) } })
    $cmb.add_SelectedIndexChanged({ if ($cmb.SelectedIndex -gt 0) { $tTal.Text = [string]@($Config.repo_sablonlari)[$cmb.SelectedIndex - 1].metin } })
    $bKl.add_Click({ $d = New-Object System.Windows.Forms.FolderBrowserDialog; if ($d.ShowDialog() -eq 'OK') { $tKl.Text = Join-Path $d.SelectedPath (ConvertTo-RepoAd $(if ($tAd.Text) { $tAd.Text } else { $tUrl.Text })); $tKl.Modified = $true } })
    $script:RepoEkleSonuc = $null
    $ok.add_Click({
        try {
            $script:RepoEkleSonuc = Add-Repo $tUrl.Text $tAd.Text $tTal.Text $cC.Checked $cG.Checked $tKl.Text.Trim() $tDal.Text.Trim()
            $script:RepoEkleIndir = $cI.Checked; $script:RepoEkleOner = $cO.Checked
            $f.DialogResult = 'OK'; $f.Close()
        } catch { [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'Repo') | Out-Null }
    })
    [void]$f.ShowDialog($form)
    $f.Dispose()
    return $script:RepoEkleSonuc
}
function Update-RepoListesi {
    $script:LvRepo.Items.Clear()
    foreach ($r in @((Read-RepoVerisi).repolar)) {
        $it = New-Object System.Windows.Forms.ListViewItem([string]$r.ad)
        $var = Test-Path -LiteralPath (Join-Path $r.klasor '.git')
        $erisim = @(); if ($r.claude) { $erisim += 'Claude' }; if ($r.glm) { $erisim += 'GLM' }
        [void]$it.SubItems.Add($(if ($var) { 'Indirildi' } else { 'Indirilmedi' }))
        [void]$it.SubItems.Add($(if ($erisim) { $erisim -join ' + ' } else { 'kapali' }))
        [void]$it.SubItems.Add([string]$r.klasor)
        $kat = Get-KatalogKaydi $r.url
        [void]$it.SubItems.Add($(if ($kat) { '[' + $kat.amac + '] ' } else { '' }) + (Get-RepoTalimati $r))
        $it.Tag = [string]$r.ad
        $it.ForeColor = $(if ($var) { $Tema.Yesil } else { $Tema.Turuncu })
        [void]$script:LvRepo.Items.Add($it)
    }
}
function Get-SeciliRepo {
    if ($script:LvRepo.SelectedItems.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show('Listeden bir repo sec.', 'Repolarim') | Out-Null; return $null }
    return (Find-Repo (Read-RepoVerisi) ([string]$script:LvRepo.SelectedItems[0].Tag))
}
function Complete-RepoDegisikligi {
    Sync-RepoIzinleri
    [void](Write-KuralDosyasi)
    Update-RepoListesi
}
function Invoke-RepoIndir($R) {
    $form.UseWaitCursor = $true
    $kod = Install-Repo $R
    $form.UseWaitCursor = $false
    if ($kod -eq 0) { Write-Log "Repo hazir: $($R.ad) -> $($R.klasor)" 'OK' } else { Write-Log "Repo indirilemedi/guncellenemedi: $($R.ad) (cikis $kod)" 'HATA' }
    Complete-RepoDegisikligi
}
function New-RepolarSayfasi {
    $sayfa = New-Object System.Windows.Forms.TabPage; $sayfa.Text = '  Repolarim  '; $sayfa.BackColor = $Tema.Kart
    $lvr = New-Object System.Windows.Forms.ListView
    $lvr.View = 'Details'; $lvr.FullRowSelect = $true; $lvr.Dock = 'Fill'; $lvr.BorderStyle = 'None'; $lvr.MultiSelect = $false
    $lvr.Font = New-TemaYazi 9.5; $lvr.SmallImageList = $script:SatirBoyu; $lvr.HeaderStyle = 'Nonclickable'
    [void]$lvr.Columns.Add('Repo', 190); [void]$lvr.Columns.Add('Durum', 100); [void]$lvr.Columns.Add('Erisim', 110); [void]$lvr.Columns.Add('Klasor', 300); [void]$lvr.Columns.Add('Nasil kullanilacak', 420)
    $script:LvRepo = $lvr
    $ust = New-Object System.Windows.Forms.FlowLayoutPanel
    $ust.Dock = 'Top'; $ust.Height = 52; $ust.Padding = New-Object System.Windows.Forms.Padding(8, 9, 8, 0); $ust.BackColor = $Tema.Zemin
    function New-RD([string]$m, [int]$g, [string]$tur) { $d = New-Object System.Windows.Forms.Button; $d.Text = $m; $d.Width = $g; $d.Height = 32; $d.Margin = New-Object System.Windows.Forms.Padding(0, 0, 8, 0); Set-DugmeStili $d $tur; [void]$ust.Controls.Add($d); return $d }
    $bEkle = New-RD 'Repo Ekle' 120 'ana'
    $bIndir = New-RD 'Indir / Guncelle' 140 ''
    $bHepsi = New-RD 'Hepsini Guncelle' 140 ''
    $bIcerik = New-RD 'Icerigini Gor' 120 ''
    $bAc = New-RD 'Klasoru Ac' 110 ''
    $bDuz = New-RD 'Duzenle' 90 ''
    $bSil = New-RD 'Kaldir' 90 ''
    $bilgi = New-Object System.Windows.Forms.Label
    $bilgi.Dock = 'Bottom'; $bilgi.Height = 40; $bilgi.Padding = New-Object System.Windows.Forms.Padding(10, 4, 10, 0); $bilgi.ForeColor = $Tema.Soluk; $bilgi.BackColor = $Tema.Zemin
    $bilgi.Text = "Ekledigin repolar indirilir, Claude'un izinli klasorlerine eklenir ve 'Nasil kullanilacak' talimatiyla birlikte kurallar dosyasina yazilir. CLAUDE.md'ye dokunulmaz; her projede Claude ve GLM bu repolari bilir."
    $bEkle.add_Click({ $r = Show-RepoEkle $null; if ($r) { Write-Log "Repo eklendi: $($r.ad)" 'OK'; if ($script:RepoEkleIndir) { Invoke-RepoIndir $r } else { Complete-RepoDegisikligi }; if ($script:RepoEkleOner) { Send-RepoOnerisi $r } } })
    $bIndir.add_Click({ $r = Get-SeciliRepo; if ($r) { Invoke-RepoIndir $r } })
    $bHepsi.add_Click({ foreach ($r in @((Read-RepoVerisi).repolar)) { [void](Install-Repo $r) }; Complete-RepoDegisikligi })
    $bIcerik.add_Click({ $r = Get-SeciliRepo; if ($r) { Show-IcerikPenceresi "Repo: $($r.ad)" (Get-RepoIcerik $r) $r.url $r.klasor } })
    $bAc.add_Click({ $r = Get-SeciliRepo; if ($r) { if (Test-Path -LiteralPath $r.klasor) { Start-Process explorer.exe ('"' + $r.klasor + '"') } else { [System.Windows.Forms.MessageBox]::Show('Repo henuz indirilmedi.', 'Repolarim') | Out-Null } } })
    $bDuz.add_Click({ $r = Get-SeciliRepo; if ($r) { $y = Show-RepoEkle $r; if ($y) { Complete-RepoDegisikligi; if ($script:RepoEkleOner) { Send-RepoOnerisi $y } } } })
    $bSil.add_Click({
        $r = Get-SeciliRepo; if (-not $r) { return }
        $c = [System.Windows.Forms.MessageBox]::Show("'$($r.ad)' listeden kaldirilsin mi?`r`n`r`nEvet: listeden kaldir ve indirilen klasoru de sil`r`nHayir: yalniz listeden kaldir, klasor kalsin`r`nIptal: vazgec", 'Repo kaldir', 'YesNoCancel', 'Question')
        if ($c -eq 'Cancel') { return }
        [void](Remove-Repo $r.ad ($c -eq 'Yes'))
        Write-Log "Repo kaldirildi: $($r.ad)" 'OK'
        Complete-RepoDegisikligi
    })
    $lvr.add_ItemActivate({ $r = Get-SeciliRepo; if ($r) { Show-IcerikPenceresi "Repo: $($r.ad)" (Get-RepoIcerik $r) $r.url $r.klasor } })
    $sayfa.Controls.Add($lvr); $sayfa.Controls.Add($ust); $sayfa.Controls.Add($bilgi)
    return $sayfa
}
