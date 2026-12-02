@echo off
REM ======================================================================
REM  ClaudeAc.bat - Claude Code'u istedigin klasorde acar.
REM
REM  Kullanim:
REM    - Cift tikla: klasor ve konusma secimi sorulur
REM    - Bir klasoru bu dosyanin UZERINE SURUKLE-BIRAK: o klasorde acar
REM    - Komut satiri: ClaudeAc.bat "C:\projem" [yeni|devam|sec] [hesap]
REM
REM  Masaustune kopyalayabilirsin; her yerden calisir.
REM  Son kullanilan klasor hatirlanir (%LOCALAPPDATA%\RepoKurulum\son-klasor.txt).
REM ======================================================================
setlocal EnableExtensions
title Claude Code
set "AYAR=%LOCALAPPDATA%\RepoKurulum"
set "SON=%AYAR%\son-klasor.txt"
set "GECMIS=%AYAR%\son-klasorler.txt"
if not exist "%AYAR%" mkdir "%AYAR%" >nul 2>&1

REM Claude'un kuruldugu yerler PATH'te olmayabilir (yeni kurulumdan sonra)
set "PATH=%PATH%;%USERPROFILE%\.local\bin;%APPDATA%\npm"
where claude >nul 2>&1
if errorlevel 1 (
  echo [HATA] Claude Code bulunamadi.
  echo        Once kurulumu calistir: RepoKurulum.bat
  goto :bitir_hata
)

set "KLASOR=%~1"
set "MOD=%~2"
set "HESAP=%~3"
set "SONH=%AYAR%\son-hesap.txt"
set "HBETIK=%USERPROFILE%\.claude\repokurulum-hesap.ps1"
if defined HESAP goto :hesap_hazirla
if not exist "%HBETIK%" goto :hesap_bitti
set "ONCEKIH=ana"
if exist "%SONH%" set /p ONCEKIH=<"%SONH%"
echo.
echo  Hangi Claude hesabi?  Kayitli hesaplar:
for /f "usebackq delims=" %%H in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HBETIK%" -Liste`) do echo    - %%H
echo.
set /p HESAP= Hesap adi [Enter = %ONCEKIH%, yeni ad = yeni hesap]: 
if not defined HESAP set "HESAP=%ONCEKIH%"

:hesap_hazirla
if not exist "%HBETIK%" goto :hesap_bitti
>"%SONH%" echo %HESAP%
set "PROFIL="
for /f "usebackq delims=" %%P in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HBETIK%" -Ad "%HESAP%"`) do set "PROFIL=%%P"
if defined PROFIL (set "CLAUDE_CONFIG_DIR=%PROFIL%") else (set "CLAUDE_CONFIG_DIR=")

:hesap_bitti
if defined KLASOR goto :klasor_kontrol

REM ---------------------------------------------------------------- Klasor secimi
set "N=0"
if not exist "%GECMIS%" if exist "%SON%" copy /y "%SON%" "%GECMIS%" >nul
echo.
echo  Claude Code hangi klasorde acilsin?
echo.
if exist "%GECMIS%" (
  echo  Son kullanilan klasorler:
  for /f "usebackq delims=" %%L in ("%GECMIS%") do call :listele "%%L"
  echo.
)
echo    [S] Klasor sec (pencere acilir)
echo    [K] Kullanici klasorum: %USERPROFILE%
echo.
set "SECENEK="
for /l %%I in (1,1,%N%) do call set "SECENEK=%%SECENEK%%%%I"
choice /c %SECENEK%SK /n /m " Secim: "
set /a SEC=%errorlevel%
set /a SON_S=N+1
set /a SON_K=N+2
if %SEC%==%SON_K% (set "KLASOR=%USERPROFILE%" & goto :klasor_kontrol)
if %SEC%==%SON_S% goto :klasor_sec
call set "KLASOR=%%K%SEC%%%"
if defined KLASOR goto :klasor_kontrol

:klasor_sec
if defined ONCEKI (set "KLASOR=%ONCEKI%" & goto :klasor_kontrol)

:klasor_sec
for /f "usebackq delims=" %%K in (`powershell -NoProfile -STA -Command "Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.Form; $f.TopMost = $true; $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = 'Claude Code hangi klasorde calissin?'; $d.ShowNewFolderButton = $true; if ($d.ShowDialog($f) -eq 'OK') { $d.SelectedPath }"`) do set "KLASOR=%%K"
if not defined KLASOR (
  echo Klasor secilmedi.
  goto :bitir_hata
)

:klasor_kontrol
if not exist "%KLASOR%\" (
  echo [HATA] Klasor bulunamadi: "%KLASOR%"
  goto :bitir_hata
)
>"%SON%" echo %KLASOR%
>"%GECMIS%.tmp" echo %KLASOR%
set "N=0"
if exist "%GECMIS%" for /f "usebackq delims=" %%L in ("%GECMIS%") do call :gecmise_ekle "%%L"
move /y "%GECMIS%.tmp" "%GECMIS%" >nul

REM ---------------------------------------------------------------- Konusma secimi
if /i "%MOD%"=="yeni"  goto :calistir
if /i "%MOD%"=="devam" goto :calistir
if /i "%MOD%"=="sec"   goto :calistir
echo.
echo    [1] Yeni konusma
echo    [2] Bu klasordeki son konusmaya devam et
echo    [3] Eski konusmalardan sec
echo.
choice /c 123 /n /m " Secim [1/2/3]: "
set "MOD=yeni"
if errorlevel 2 set "MOD=devam"
if errorlevel 3 set "MOD=sec"

:calistir
set "ARAC=claude"
set "ARAC_ADI=claude"
if /i "%HESAP%"=="glm" (
  set "ARAC=%USERPROFILE%\.local\bin\glm-kod.cmd"
  set "ARAC_ADI=glm-kod"
  set "REPOKURULUM_GLM_SEKME=1"
)
if /i "%HESAP%"=="glm" if not exist "%USERPROFILE%\.local\bin\glm-kod.cmd" (
  echo [HATA] GLM kurulu degil. Repo Kurulum'da "GLM kod ajanlari" bilesenini kur.
  goto :bitir_hata
)
set "BAYRAK="
if /i "%MOD%"=="devam" set "BAYRAK=--continue"
if /i "%MOD%"=="sec"   set "BAYRAK=--resume"
cd /d "%KLASOR%"
title Claude Code - %HESAP% - %KLASOR%
echo.
echo  Hesap  : %HESAP%
echo  Klasor : %KLASOR%
echo  Komut  : %ARAC_ADI% %BAYRAK%
echo  (Cikmak icin Claude icinde /exit yaz veya Ctrl+C'ye iki kez bas)
echo  Ilk kez acilan klasorde "Quick safety check" sorusu gelir: kendi klasorunse "Yes, I trust this folder" sec.
echo  Claude'a ilk girisinde tarayici acilir, hesabinla giris yap. Sonra /mcp ile sunuculari kontrol edebilirsin.
echo.
if "%CLAUDEAC_KURU%"=="1" (
  echo KURU CALISMA: %ARAC_ADI% %BAYRAK% HESAP=%HESAP% CLAUDE_CONFIG_DIR=%CLAUDE_CONFIG_DIR%
  endlocal & exit /b 0
)
REM Acmadan once Claude Code'u guncelle (yeni surum varsa indirilir; yoksa birkac saniye surer)
REM Atlamak icin: set CLAUDEAC_GUNCELLEME=0
if not "%CLAUDEAC_GUNCELLEME%"=="0" (
  echo  Claude Code guncelleme kontrolu...
  call claude update > "%AYAR%\claude-update.txt" 2>&1
  findstr /i /c:"updated" /c:"guncellendi" /c:"Successfully" "%AYAR%\claude-update.txt" >nul && echo  Claude Code guncellendi.
  findstr /i /c:"up to date" /c:"latest version" /c:"already" "%AYAR%\claude-update.txt" >nul && echo  Claude Code guncel.
  findstr /i /c:"Error" /c:"Failed" "%AYAR%\claude-update.txt" >nul && echo  Guncelleme yapilamadi; Claude mevcut surumle aciliyor. Ayrinti: %AYAR%\claude-update.txt
  echo.
)
call "%ARAC%" %BAYRAK%
echo.
echo  %ARAC_ADI% kapandi.
pause
endlocal & exit /b 0

:listele
if not exist "%~1\" goto :eof
set /a N+=1
if %N% GTR 9 (set /a N=9 & goto :eof)
set "K%N%=%~1"
echo    [%N%] %~1
goto :eof

:gecmise_ekle
if /i "%~1"=="%KLASOR%" goto :eof
set /a N+=1
if %N% GEQ 9 goto :eof
>>"%GECMIS%.tmp" echo %~1
goto :eof

:bitir_hata
echo.
if not "%CLAUDEAC_KURU%"=="1" pause
endlocal & exit /b 1
