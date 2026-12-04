# repokurulum
param([switch]$Liste, [string]$Ekle, [string]$Sil)
$ErrorActionPreference = 'Continue'
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$McpUrl = 'https://api.githubcopilot.com/mcp/'
$JsonYolu = Join-Path $env:USERPROFILE '.claude.json'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ";$env:USERPROFILE\.local\bin;$env:APPDATA\npm"

function Get-DuzAd([string]$s) {
    $t = $s.Trim().ToLower()
    $t = $t.Replace([string][char]0x00E7, 'c').Replace([string][char]0x011F, 'g').Replace([string][char]0x0131, 'i').Replace([string][char]0x00F6, 'o').Replace([string][char]0x015F, 's').Replace([string][char]0x00FC, 'u')
    return (($t -replace '[^a-z0-9_-]+', '-').Trim('-'))
}
function Get-Hesaplar {
    $sonuc = @()
    if (-not (Test-Path -LiteralPath $JsonYolu)) { return $sonuc }
    try { $j = [IO.File]::ReadAllText($JsonYolu) | ConvertFrom-Json } catch { return $sonuc }
    if (-not $j.mcpServers) { return $sonuc }
    foreach ($p in $j.mcpServers.PSObject.Properties) {
        if ($p.Name -match '^github(-|$)' -and [string]$p.Value.url -like '*githubcopilot.com*') {
            $giris = [Environment]::GetEnvironmentVariable(('GITHUB_GIRIS_' + ($p.Name -replace '[^A-Za-z0-9]', '_').ToUpper()), 'User')
            $sonuc += [pscustomobject]@{ Ad = $p.Name; Kullanici = [string]$giris }
        }
    }
    return $sonuc
}
function Test-Token([string]$Token) {
    try {
        $r = Invoke-RestMethod -Uri 'https://api.github.com/user' -Headers @{ Authorization = "Bearer $Token"; 'User-Agent' = 'repokurulum' } -TimeoutSec 20
        return [string]$r.login
    } catch { return $null }
}
function Add-Hesap([string]$Ad, [string]$Token) {
    $Token = $Token.Trim()
    $login = Test-Token $Token
    if (-not $login) { return 'Token gecersiz ya da GitHub erisilemedi.' }
    $ad = Get-DuzAd $Ad
    if (-not $ad) { $ad = Get-DuzAd $login }
    $mcp = if ($ad -eq 'github') { 'github' } else { 'github-' + $ad }
    & cmd /d /c "claude mcp remove $mcp -s user" 2>&1 | Out-Null
    $cikti = & cmd /d /c "claude mcp add -s user --transport http $mcp $McpUrl -H `"Authorization: Bearer $Token`"" 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { return "MCP eklenemedi: $cikti" }
    $anahtar = ($mcp -replace '[^A-Za-z0-9]', '_').ToUpper()
    [Environment]::SetEnvironmentVariable('GITHUB_PAT_' + $anahtar, $Token, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_GIRIS_' + $anahtar, $login, 'User')
    if (Get-Command gh -ErrorAction SilentlyContinue) { $Token | & gh auth login --with-token --hostname github.com 2>&1 | Out-Null }
    return "OK: $mcp -> $login"
}
function Remove-Hesap([string]$Mcp) {
    & cmd /d /c "claude mcp remove $Mcp -s user" 2>&1 | Out-Null
    $anahtar = ($Mcp -replace '[^A-Za-z0-9]', '_').ToUpper()
    [Environment]::SetEnvironmentVariable('GITHUB_PAT_' + $anahtar, $null, 'User')
    [Environment]::SetEnvironmentVariable('GITHUB_GIRIS_' + $anahtar, $null, 'User')
    return "Silindi: $Mcp"
}

if ($Liste) { Get-Hesaplar | ForEach-Object { '{0}  {1}' -f $_.Ad, $_.Kullanici }; exit 0 }
if ($Sil) { Remove-Hesap $Sil; exit 0 }
if ($Ekle) {
    $tok = $env:GITHUB_YENI_TOKEN
    if (-not $tok) { $g = Read-Host 'GitHub token' -AsSecureString; $tok = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($g)) }
    $s = Add-Hesap $Ekle $tok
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
    foreach ($h in (Get-Hesaplar)) { $it = New-Object System.Windows.Forms.ListViewItem($h.Ad); [void]$it.SubItems.Add($h.Kullanici); [void]$lv.Items.Add($it) }
}
$bEkle.add_Click({
    if (-not $tTok.Text.Trim()) { $durum.Text = 'Token gir.'; return }
    $f.UseWaitCursor = $true; $durum.Text = 'Dogrulaniyor...'; [System.Windows.Forms.Application]::DoEvents()
    $durum.Text = Add-Hesap $tAd.Text $tTok.Text
    $f.UseWaitCursor = $false
    if ($durum.Text -like 'OK:*') { $tTok.Text = ''; $tAd.Text = ''; $durum.Text += "  - Acik Claude pencerelerini yeniden acinca gorunur." }
    Update-Liste
})
$bSil.add_Click({
    if ($lv.SelectedItems.Count -eq 0) { $durum.Text = 'Listeden bir hesap sec.'; return }
    $durum.Text = Remove-Hesap $lv.SelectedItems[0].Text
    Update-Liste
})
$f.Controls.AddRange(@($bilgi, $lv, $e1, $tAd, $e2, $tTok, $link, $izin, $bEkle, $bSil, $bKapat, $durum))
$f.CancelButton = $bKapat
Update-Liste
[void]$f.ShowDialog()
