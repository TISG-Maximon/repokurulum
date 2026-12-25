# repokurulum
param([switch]$Liste, [string]$Ekle, [string]$Sil, [string]$Kimlik, [switch]$GitKur, [switch]$Yenile)
$ErrorActionPreference = 'Continue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$McpUrl = 'https://api.githubcopilot.com/mcp/'
$JsonYolu = Join-Path $env:USERPROFILE '.claude.json'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ";$env:USERPROFILE\.local\bin;$env:APPDATA\npm"

function Test-TokenBicimi([string]$t) { return ($t -cmatch '^(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_.-]{10,2048}$') }
function Test-GirisBicimi([string]$g) { return ($g -cmatch '^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$') }
function Get-DuzAd([string]$s) {
    $t = $s.Trim().ToLower()
    $t = $t.Replace([string][char]0x00E7, 'c').Replace([string][char]0x011F, 'g').Replace([string][char]0x0131, 'i').Replace([string][char]0x00F6, 'o').Replace([string][char]0x015F, 's').Replace([string][char]0x00FC, 'u')
    return (($t -replace '[^a-z0-9_-]+', '-').Trim('-'))
}
function New-JsonAraci {
    Add-Type -AssemblyName System.Web.Extensions
    $a = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $a.MaxJsonLength = [int]::MaxValue
    $a.RecursionLimit = 512
    return $a
}
function Read-ClaudeSunuculari {
    $script:JsonHatasi = ''
    $sonuc = @{}
    if (-not (Test-Path -LiteralPath $JsonYolu)) { return $sonuc }
    for ($i = 0; $i -lt 5; $i++) {
        try {
            $metin = [IO.File]::ReadAllText($JsonYolu)
            if (-not $metin.Trim()) { $script:JsonHatasi = ''; return $sonuc }
            $j = (New-JsonAraci).DeserializeObject($metin)
            $script:JsonHatasi = ''
            if ($j.ContainsKey('mcpServers') -and $j['mcpServers']) {
                foreach ($ad in @($j['mcpServers'].Keys)) { $sonuc[[string]$ad] = $j['mcpServers'][$ad] }
            }
            return $sonuc
        } catch { $script:JsonHatasi = $_.Exception.Message; Start-Sleep -Milliseconds 300 }
    }
    return $sonuc
}
function Get-McpBaslik([string]$Mcp) {
    $t = Read-ClaudeSunuculari
    if (-not $t.ContainsKey($Mcp)) { return $null }
    try { return [string]$t[$Mcp]['headers']['Authorization'] } catch { return '' }
}
function Set-ClaudeSunucusu([string]$Mcp, [string]$Token) {
    try {
        $a = New-JsonAraci
        $metin = ''
        if (Test-Path -LiteralPath $JsonYolu) { $metin = [IO.File]::ReadAllText($JsonYolu) }
        if (-not $metin.Trim()) { $metin = '{}' }
        $j = $a.DeserializeObject($metin)
        $adet = $j.Count
        if (-not $j.ContainsKey('mcpServers') -or -not $j['mcpServers']) { $j['mcpServers'] = $a.DeserializeObject('{}') }
        if ($Token) { $j['mcpServers'][$Mcp] = $a.DeserializeObject('{"type":"http","url":"' + $McpUrl + '","headers":{"Authorization":"Bearer ' + $Token + '"}}') }
        else { [void]$j['mcpServers'].Remove($Mcp) }
        $yeni = $a.Serialize($j)
        if ($a.DeserializeObject($yeni).Count -lt $adet) { return 'yeni icerik eksik cikti, dosyaya dokunulmadi' }
        $gecici = $JsonYolu + '.repokurulum.tmp'
        [IO.File]::WriteAllText($gecici, $yeni, $Utf8)
        if (Test-Path -LiteralPath $JsonYolu) { [IO.File]::Replace($gecici, $JsonYolu, $JsonYolu + '.repokurulum.bak') }
        else { [IO.File]::Move($gecici, $JsonYolu) }
        return ''
    } catch { return $_.Exception.Message }
}
function Invoke-ClaudeMcp([string]$Argumanlar) {
    if ($script:ClaudeTakildi) { return 124 }
    $cmd = $env:ComSpec; if (-not $cmd) { $cmd = 'cmd.exe' }
    $r = Invoke-Komut $cmd ('/d /c claude mcp ' + $Argumanlar) '' 20
    if ($r.Kod -eq 124) { $script:ClaudeTakildi = $true; Write-Adim 'claude komutu 20 sn cevap vermedi; ayar dosyasina dogrudan yaziliyor' }
    return $r.Kod
}
function Add-McpKaydi([string]$Mcp, [string]$Token) {
    $istenen = 'Bearer ' + $Token
    $eski = Get-McpBaslik $Mcp
    if ($script:JsonHatasi) { Write-Adim ('.claude.json okunamadi: ' + $script:JsonHatasi); return "Claude ayar dosyasi okunamiyor ($JsonYolu): $($script:JsonHatasi)" }
    if ($eski -ceq $istenen) { return '' }
    if ($null -ne $eski) { [void](Invoke-ClaudeMcp "remove $Mcp -s user") }
    [void](Invoke-ClaudeMcp "add -s user --transport http $Mcp $McpUrl -H `"Authorization: Bearer $Token`"")
    if ((Get-McpBaslik $Mcp) -ceq $istenen) { return '' }
    $h = Set-ClaudeSunucusu $Mcp $Token
    if ($h) { return $h }
    if ((Get-McpBaslik $Mcp) -ceq $istenen) { return '' }
    return 'kayit yazildi ama dogrulanamadi'
}
function Remove-McpKaydi([string]$Mcp) {
    $eski = Get-McpBaslik $Mcp
    if ($script:JsonHatasi) { return "Claude ayar dosyasi okunamiyor ($JsonYolu): $($script:JsonHatasi)" }
    if ($null -eq $eski) { return '' }
    [void](Invoke-ClaudeMcp "remove $Mcp -s user")
    if ($null -eq (Get-McpBaslik $Mcp)) { return '' }
    return (Set-ClaudeSunucusu $Mcp '')
}
function Get-Hesaplar {
    $sonuc = @()
    $t = Read-ClaudeSunuculari
    foreach ($ad in @($t.Keys | Sort-Object)) {
        $url = ''; try { $url = [string]$t[$ad]['url'] } catch { }
        if ($ad -match '^github(-|$)' -and $url -like '*githubcopilot.com*') {
            $giris = [Environment]::GetEnvironmentVariable(('GITHUB_GIRIS_' + ($ad -replace '[^A-Za-z0-9]', '_').ToUpper()), 'User')
            $sonuc += [pscustomobject]@{ Ad = $ad; Kullanici = [string]$giris }
        }
    }
    return $sonuc
}
$script:BuBetik = $PSCommandPath
$script:GhLog = Join-Path $env:LOCALAPPDATA 'RepoKurulum\logs\github-hesap.log'
function Write-Adim([string]$Metin) {
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path $script:GhLog) | Out-Null
        Add-Content -LiteralPath $script:GhLog -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $Metin) -Encoding UTF8
    } catch { }
    if ($script:AdimYaz) { [Console]::Out.WriteLine('ADIM ' + $Metin); [Console]::Out.Flush() }
}
function Invoke-Komut([string]$Dosya, [string]$Argumanlar, [string]$Girdi = '', [int]$Sure = 90) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo($Dosya, $Argumanlar)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardInput = $true
    $psi.EnvironmentVariables['GH_PROMPT_DISABLED'] = '1'
    $psi.EnvironmentVariables['CI'] = '1'
    try { $p = [System.Diagnostics.Process]::Start($psi) } catch { return [pscustomobject]@{ Kod = 9009; Cikti = $_.Exception.Message } }
    try { if ($Girdi) { $p.StandardInput.Write($Girdi) }; $p.StandardInput.Close() } catch { }
    $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($Sure * 1000)) {
        try { & taskkill.exe /T /F /PID $p.Id 2>&1 | Out-Null } catch { }
        return [pscustomobject]@{ Kod = 124; Cikti = "zaman asimi ($Sure sn)" }
    }
    try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($o, $e), 3000) } catch { }
    $c = ''
    if ($o.IsCompleted) { $c += [string]$o.Result }
    if ($e.IsCompleted) { $c += [string]$e.Result }
    return [pscustomobject]@{ Kod = $p.ExitCode; Cikti = $c }
}
function Test-Token([string]$Token) {
    try {
        $r = Invoke-RestMethod -Uri 'https://api.github.com/user' -Headers @{ Authorization = "Bearer $Token"; 'User-Agent' = 'repokurulum' } -TimeoutSec 20
        return [string]$r.login
    } catch { return $null }
}
function Add-Hesap([string]$Ad, [string]$Token) {
    $Token = $Token.Trim()
    if (-not (Test-TokenBicimi $Token)) { return 'Token gecersiz (GitHub token bicimi degil).' }
    Write-Adim 'Token GitHub ile dogrulaniyor'
    $login = Test-Token $Token
    if (-not $login) { Write-Adim 'Token dogrulanamadi'; return 'Token gecersiz ya da GitHub erisilemedi.' }
    $ad = Get-DuzAd $Ad
    if (-not $ad) { $ad = Get-DuzAd $login }
    $mcp = if ($ad -eq 'github') { 'github' } else { 'github-' + $ad }
    $anahtar = ($mcp -replace '[^A-Za-z0-9]', '_').ToUpper()
    [Environment]::SetEnvironmentVariable('GITHUB_PAT_' + $anahtar, $Token, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_GIRIS_' + $anahtar, $login, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_MCP_' + $anahtar, $mcp, 'User')
    Write-Adim "Hesap kaydedildi ($login); Claude'a MCP sunucusu ekleniyor: $mcp"
    $h = Add-McpKaydi $mcp $Token
    if ($h) { Write-Adim "MCP eklenemedi: $h"; return "Hesap kaydedildi ama Claude'a eklenemedi: $h" }
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        Write-Adim 'gh komutuna ekleniyor'
        $g = Invoke-Komut ((Get-Command gh | Select-Object -First 1).Source) 'auth login --with-token --hostname github.com' ($Token + "`n") 60
        if ($g.Kod -ne 0) { Write-Adim "gh eklenemedi (kod $($g.Kod)); atlandi" }
    }
    Write-Adim 'git kimlik yardimcisi ayarlaniyor'
    Set-GitKimlik | Out-Null
    Write-Adim "Tamam: $mcp -> $login"
    return "OK: $mcp -> $login"
}
function Remove-Hesap([string]$Mcp) {
    if ($Mcp -notmatch '^github(-[A-Za-z0-9_-]+)?$') { return "Gecersiz hesap adi: $Mcp" }
    Write-Adim "Siliniyor: $Mcp"
    $h = Remove-McpKaydi $Mcp
    if ($h) { Write-Adim "Silinemedi: $h"; return "Silinemedi: $h" }
    $anahtar = ($Mcp -replace '[^A-Za-z0-9]', '_').ToUpper()
    [Environment]::SetEnvironmentVariable('GITHUB_PAT_' + $anahtar, $null, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_GIRIS_' + $anahtar, $null, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_MCP_' + $anahtar, $null, 'User')
    Write-Adim "Silindi: $Mcp"
    return "Silindi: $Mcp"
}

$EslemeYolu = Join-Path $env:LOCALAPPDATA 'RepoKurulum\github-repo-hesap.json'
function Get-TokenHesaplari {
    $liste = @(); $gorulen = @{}
    $ortam = [Environment]::GetEnvironmentVariables('User')
    foreach ($ad in @($ortam.Keys | Sort-Object)) {
        if ($ad -notmatch '^GITHUB_PAT(_.+)?$') { continue }
        $ek = $Matches[1]
        $tok = [string]$ortam[$ad]
        if (-not (Test-TokenBicimi $tok) -or $gorulen.ContainsKey($tok)) { continue }
        $gorulen[$tok] = $true
        $giris = ''
        if ($ek) { $giris = [string]$ortam['GITHUB_GIRIS' + $ek] }
        if ($giris -and -not (Test-GirisBicimi $giris)) { $giris = '' }
        $liste += [pscustomobject]@{ Token = $tok; Giris = $giris }
    }
    return $liste
}
function Read-Esleme {
    try { if (Test-Path -LiteralPath $EslemeYolu) { return ([IO.File]::ReadAllText($EslemeYolu) | ConvertFrom-Json) } } catch { }
    return (New-Object PSObject)
}
function Save-Esleme($e) {
    New-Item -ItemType Directory -Force -Path (Split-Path $EslemeYolu) | Out-Null
    [IO.File]::WriteAllText($EslemeYolu, ($e | ConvertTo-Json -Depth 4), $Utf8)
}
function Get-Giris($h) {
    if ($h.Giris) { return $h.Giris }
    $l = Test-Token $h.Token
    if ($l) { $h.Giris = $l }
    return $h.Giris
}
function Get-RepoErisim([string]$Token, [string]$Repo) {
    try {
        $r = Invoke-RestMethod -Uri ('https://api.github.com/repos/' + $Repo) -Headers @{ Authorization = "Bearer $Token"; 'User-Agent' = 'repokurulum' } -TimeoutSec 15
        if ($r.permissions -and $r.permissions.push) { return 2 }
        return 1
    } catch { return 0 }
}
function Find-Hesap([string]$Repo, [string]$Kullanici) {
    $hesaplar = @(Get-TokenHesaplari)
    if ($hesaplar.Count -eq 0) { return $null }
    if ($Kullanici) {
        foreach ($h in $hesaplar) { if ((Get-Giris $h) -ieq $Kullanici) { return $h } }
        return $null
    }
    if ($hesaplar.Count -eq 1) { [void](Get-Giris $hesaplar[0]); return $hesaplar[0] }
    if (-not $Repo) { return $null }
    $anahtar = $Repo.ToLower()
    $e = Read-Esleme
    $kayitli = [string]$e.$anahtar
    if ($kayitli) { foreach ($h in $hesaplar) { if ((Get-Giris $h) -ieq $kayitli) { return $h } } }
    $sahip = ($Repo -split '/')[0]
    $sirali = @($hesaplar | Where-Object { (Get-Giris $_) -ieq $sahip }) + @($hesaplar | Where-Object { (Get-Giris $_) -ine $sahip })
    $okuyan = $null; $secilen = $null
    foreach ($h in $sirali) {
        $d = Get-RepoErisim $h.Token $Repo
        if ($d -eq 2) { $secilen = $h; break }
        if ($d -eq 1 -and -not $okuyan) { $okuyan = $h }
    }
    if (-not $secilen) { $secilen = $okuyan }
    if (-not $secilen) { $secilen = @($hesaplar | Where-Object { $_.Giris -ieq $sahip })[0] }
    if ($secilen -and (Get-Giris $secilen)) {
        $e | Add-Member -NotePropertyName $anahtar -NotePropertyValue $secilen.Giris -Force
        Save-Esleme $e
    }
    return $secilen
}
function Invoke-Kimlik([string]$Islem) {
    $alan = @{}
    foreach ($satir in ([Console]::In.ReadToEnd() -split "`r?`n")) {
        $i = $satir.IndexOf('=')
        if ($i -gt 0) { $alan[$satir.Substring(0, $i)] = $satir.Substring($i + 1) }
    }
    if ($alan['host'] -ne 'github.com' -or $alan['protocol'] -ne 'https') { return }
    $repo = ([string]$alan['path']).Trim('/') -replace '\.git$', ''
    if ($repo) { $repo = (($repo -split '/')[0..1]) -join '/' }
    if ($Islem -eq 'erase') {
        if ($repo) {
            $e = Read-Esleme
            $anahtar = $repo.ToLower()
            if ($e.PSObject.Properties[$anahtar]) { $e.PSObject.Properties.Remove($anahtar); Save-Esleme $e }
        }
        return
    }
    if ($Islem -ne 'get') { return }
    $h = Find-Hesap $repo ([string]$alan['username'])
    if (-not $h -or -not $h.Giris) { return }
    [Console]::Out.Write("username=" + $h.Giris + "`npassword=" + $h.Token + "`n")
}
function Invoke-Git([string]$Argumanlar) {
    $g = (Get-Command git -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    $psi = New-Object System.Diagnostics.ProcessStartInfo($g, $Argumanlar)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    try { $p.StandardInput.Close() } catch { }
    $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit(30000)) { try { $p.Kill() } catch { }; return 124 }
    $p.WaitForExit()
    return $p.ExitCode
}
function Set-GitKimlik {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return 'git yok' }
    $k = 'credential.https://github.com.helper'
    [void](Invoke-Git "config --global --unset-all $k")
    [void](Invoke-Git "config --global --add $k `"`"")
    [void](Invoke-Git ("config --global --add $k `"!powershell.exe -NoProfile -ExecutionPolicy Bypass -File \`"`$USERPROFILE/.claude/repokurulum-github.ps1\`" -Kimlik`""))
    if ((Invoke-Git 'credential-manager --version') -eq 0) { [void](Invoke-Git "config --global --add $k manager") }
    [void](Invoke-Git 'config --global credential.https://github.com.useHttpPath true')
    return 'git kimlik yardimcisi ayarlandi'
}

function Sync-Hesaplar {
    $ortam = [Environment]::GetEnvironmentVariables('User')
    $kayitli = @(Get-Hesaplar | ForEach-Object { $_.Ad })
    $sonuc = @()
    foreach ($ad in @($ortam.Keys | Sort-Object)) {
        if ($ad -notmatch '^GITHUB_PAT_(.+)$') { continue }
        $anahtar = $Matches[1]
        $mcp = [string]$ortam['GITHUB_MCP_' + $anahtar]
        if (-not $mcp) { $mcp = $anahtar.ToLower().Replace('_', '-') }
        if ($mcp -cnotmatch '^github(-[a-z0-9_-]{1,40})?$' -or $kayitli -contains $mcp) { continue }
        $tok = [string]$ortam[$ad]
        if (-not (Test-TokenBicimi $tok)) { continue }
        $gercek = Test-Token $tok
        if ($gercek -and [string]$ortam['GITHUB_GIRIS_' + $anahtar] -cne $gercek) { [Environment]::SetEnvironmentVariable('GITHUB_GIRIS_' + $anahtar, $gercek, 'User') }
        $h = Add-McpKaydi $mcp $tok
        if ($h) { Write-Adim "$mcp baglanamadi: $h" } else { $sonuc += $mcp }
    }
    Set-GitKimlik | Out-Null
    return $sonuc
}

if ($Kimlik) { Invoke-Kimlik $Kimlik; exit 0 }
if ($GitKur) { Write-Output (Set-GitKimlik); exit 0 }
if ($Yenile) { $y = @(Sync-Hesaplar); Write-Output ('Yeniden baglanan GitHub hesaplari: ' + $(if ($y) { $y -join ', ' } else { 'yok' })); exit 0 }

function Start-GoogleEsitle {
    $ak = Join-Path $env:LOCALAPPDATA 'RepoKurulum\app\installer\aktar.ps1'
    if ((Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'RepoKurulum\google.json')) -and (Test-Path -LiteralPath $ak)) {
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $ak + '"'), '-GoogleOtomatik')
    }
}

if ($Liste) { Get-Hesaplar | ForEach-Object { '{0}  {1}' -f $_.Ad, $_.Kullanici }; exit 0 }
if ($Sil) {
    $script:AdimYaz = [bool]$env:REPOKURULUM_ADIM_YAZ
    $s = Remove-Hesap $Sil
    Write-Output $s
    if ($s -like 'Silindi:*') { exit 0 } else { exit 1 }
}
if ($Ekle) {
    $script:AdimYaz = [bool]$env:REPOKURULUM_ADIM_YAZ
    $tok = $env:GITHUB_YENI_TOKEN
    if (-not $tok) { $g = Read-Host 'GitHub token' -AsSecureString; $tok = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($g)) }
    $s = Add-Hesap $(if ($Ekle -eq '@oto') { '' } else { $Ekle }) $tok
    if ($s -like 'OK:*') { Start-GoogleEsitle }
    Write-Output $s
    if ($s -like 'OK:*') { exit 0 } else { exit 1 }
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$f = New-Object System.Windows.Forms.Form
$f.Text = 'GitHub hesaplari (Claude birden fazla GitHub gorur)'
$f.Size = New-Object System.Drawing.Size(620, 600)
$f.StartPosition = 'CenterScreen'; $f.TopMost = $true
$f.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$bilgi = New-Object System.Windows.Forms.Label
$bilgi.Text = "Her hesap Claude'a ayri bir GitHub MCP sunucusu olarak eklenir (github-<ad>). Claude, Claude hesaplari ve GLM hepsini gorur. Token: Fine-grained, ilgili repolara erisim."
$bilgi.SetBounds(12, 10, 580, 36)
$lv = New-Object System.Windows.Forms.ListView
$lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.GridLines = $true
$lv.SetBounds(12, 50, 580, 170)
[void]$lv.Columns.Add('MCP adi', 200); [void]$lv.Columns.Add('GitHub kullanicisi', 360)
$e1 = New-Object System.Windows.Forms.Label; $e1.Text = 'Ad (bos = GitHub kullanici adi):'; $e1.SetBounds(12, 232, 220, 20)
$tAd = New-Object System.Windows.Forms.TextBox; $tAd.SetBounds(235, 230, 357, 24)
$e2 = New-Object System.Windows.Forms.Label; $e2.Text = 'Token:'; $e2.SetBounds(12, 264, 220, 20)
$tTok = New-Object System.Windows.Forms.TextBox; $tTok.SetBounds(235, 262, 357, 24); $tTok.UseSystemPasswordChar = $true
$link = New-Object System.Windows.Forms.LinkLabel; $link.Text = 'https://github.com/settings/personal-access-tokens'; $link.SetBounds(235, 290, 357, 20)
$link.add_LinkClicked({ Start-Process 'https://github.com/settings/personal-access-tokens' })
$izin = New-Object System.Windows.Forms.TextBox; $izin.Multiline = $true; $izin.ReadOnly = $true; $izin.SetBounds(12, 314, 580, 120)
$izin.Font = New-Object System.Drawing.Font('Consolas', 9)
$izin.Text = "Token olustururken (Fine-grained) su izinleri sec:
  Repository access: All repositories (ya da Claude'un kullanacagi repolar)
  Actions: Read-only          Commit statuses: Read-only
  Contents: Read and write    Issues: Read and write
  Pull requests: Read and write    Workflows: Read and write
  Metadata: Read-only (zorunlu, kendiliginden gelir)
  Expiration: istedigin sure (dolunca buradan yeni token ile Guncelle)"
$bEkle = New-Object System.Windows.Forms.Button; $bEkle.Text = 'Ekle / Guncelle'; $bEkle.SetBounds(235, 444, 130, 30)
$bSil = New-Object System.Windows.Forms.Button; $bSil.Text = 'Secileni Sil'; $bSil.SetBounds(372, 444, 110, 30)
$bKapat = New-Object System.Windows.Forms.Button; $bKapat.Text = 'Kapat'; $bKapat.SetBounds(489, 444, 103, 30); $bKapat.DialogResult = 'Cancel'
$durum = New-Object System.Windows.Forms.Label; $durum.SetBounds(12, 484, 580, 60)
function Update-Liste {
    $lv.Items.Clear()
    $hesaplar = @(Get-Hesaplar)
    foreach ($h in $hesaplar) { $it = New-Object System.Windows.Forms.ListViewItem($h.Ad); [void]$it.SubItems.Add($h.Kullanici); [void]$lv.Items.Add($it) }
    if ($script:JsonHatasi) { $durum.Text = "Claude ayar dosyasi okunamiyor ($JsonYolu): " + $script:JsonHatasi; return }
    $ortam = [Environment]::GetEnvironmentVariables('User')
    foreach ($ad in @($ortam.Keys | Where-Object { $_ -match '^GITHUB_MCP_' } | Sort-Object)) {
        $mcp = [string]$ortam[$ad]
        if (@($hesaplar | ForEach-Object { $_.Ad }) -contains $mcp) { continue }
        $it = New-Object System.Windows.Forms.ListViewItem($mcp)
        [void]$it.SubItems.Add([string]$ortam[($ad -replace '^GITHUB_MCP_', 'GITHUB_GIRIS_')] + "  (Claude'a bagli degil)")
        [void]$lv.Items.Add($it)
    }
}
function Invoke-ArkaPlan([string]$ArgMetni, [string]$Token) {
    $bEkle.Enabled = $false; $bSil.Enabled = $false; $f.UseWaitCursor = $true; $durum.Text = 'Basliyor...'
    $betik = $script:BuBetik
    if (-not $betik) { $betik = Join-Path $env:USERPROFILE '.claude\repokurulum-github.ps1' }
    $psi = New-Object System.Diagnostics.ProcessStartInfo('powershell.exe', ('-NoProfile -ExecutionPolicy Bypass -File "' + $betik + '" ' + $ArgMetni))
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardInput = $true
    if ($Token) { $psi.EnvironmentVariables['GITHUB_YENI_TOKEN'] = $Token }
    $psi.EnvironmentVariables['REPOKURULUM_ADIM_YAZ'] = '1'
    $sonuc = ''; $adim = 'Basliyor'; $durdu = $false
    try {
        $p = [System.Diagnostics.Process]::Start($psi)
        try { $p.StandardInput.Close() } catch { }
        $hata = $p.StandardError.ReadToEndAsync()
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $satirlar = New-Object System.Collections.Generic.List[string]
        $okuma = $p.StandardOutput.ReadLineAsync()
        $bitti = 0
        while ($true) {
            if ($okuma.IsCompleted) {
                $satir = $okuma.Result
                if ($null -eq $satir) { break }
                $satirlar.Add($satir)
                if ($satir -like 'ADIM *') { $adim = $satir.Substring(5) }
                $okuma = $p.StandardOutput.ReadLineAsync()
                continue
            }
            if ($p.HasExited) { $bitti++; if ($bitti -gt 15) { break } }
            if ($sw.Elapsed.TotalSeconds -gt 240) { $durdu = $true; break }
            $durum.Text = '{0} ... ({1} sn)' -f $adim, [int]$sw.Elapsed.TotalSeconds
            [System.Windows.Forms.Application]::DoEvents()
            Start-Sleep -Milliseconds 100
        }
        if ($durdu) {
            try { & taskkill.exe /T /F /PID $p.Id 2>&1 | Out-Null } catch { }
            $sonuc = "Islem 4 dakikada bitmedi ve durduruldu. Son adim: $adim  Ayrinti: $($script:GhLog)"
        } else {
            $sonuc = (@($satirlar | Where-Object { $_ -notlike 'ADIM *' }) -join ' ').Trim()
            if (-not $sonuc -and $hata.Wait(2000)) { $sonuc = ([string]$hata.Result).Trim() }
            if (-not $sonuc) { $sonuc = "Sonuc alinamadi. Son adim: $adim  Ayrinti: $($script:GhLog)" }
        }
    } catch { $sonuc = 'Baslatilamadi: ' + $_.Exception.Message }
    $f.UseWaitCursor = $false; $bEkle.Enabled = $true; $bSil.Enabled = $true
    Update-Liste
    $durum.Text = $sonuc
    return $sonuc
}
$bEkle.add_Click({
    if (-not $tTok.Text.Trim()) { $durum.Text = 'Token gir.'; return }
    $adMetin = Get-DuzAd $tAd.Text
    if (-not $adMetin) { $adMetin = '@oto' }
    $sonuc = Invoke-ArkaPlan ('-Ekle "' + $adMetin + '"') $tTok.Text.Trim()
    if ($sonuc -like 'OK:*') { $tTok.Text = ''; $tAd.Text = ''; $durum.Text = $sonuc + "  - Acik Claude pencerelerini yeniden acinca gorunur." }
})
$bSil.add_Click({
    if ($lv.SelectedItems.Count -eq 0) { $durum.Text = 'Listeden bir hesap sec.'; return }
    $mcp = [string]$lv.SelectedItems[0].Text
    if ($mcp -notmatch '^github(-[A-Za-z0-9_-]+)?$') { $durum.Text = "Gecersiz hesap adi: $mcp"; return }
    [void](Invoke-ArkaPlan ('-Sil "' + $mcp + '"') '')
})
$f.Controls.AddRange(@($bilgi, $lv, $e1, $tAd, $e2, $tTok, $link, $izin, $bEkle, $bSil, $bKapat, $durum))
$f.CancelButton = $bKapat
Update-Liste
Set-GitKimlik | Out-Null
if ($env:REPOKURULUM_ARAYUZ_TEST -eq '1') {
    $f.add_Shown({
        $tAd.Text = 'arayuz'; $tTok.Text = 'ghp_gecersiz1234567890'
        $bEkle.PerformClick()
        [Console]::WriteLine('GH_EKLE ' + $durum.Text)
        foreach ($it in $lv.Items) { if ($it.Text -eq $env:REPOKURULUM_TEST_SIL) { $it.Selected = $true } }
        $bSil.PerformClick()
        [Console]::WriteLine('GH_SIL ' + $durum.Text)
        $f.Close()
    })
}
[void]$f.ShowDialog()
