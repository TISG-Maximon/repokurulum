@echo off
REM repokurulum
setlocal EnableExtensions DisableDelayedExpansion
title NotebookLM girisi
set "PATH=%USERPROFILE%\.local\bin;%PATH%"
set "PYTHONUTF8=1"
set "HESAP=%~1"
if not defined HESAP set /p HESAP= NotebookLM icin Google (Gmail) adresin: 
if not defined HESAP exit /b 1
where notebooklm >nul 2>&1
if errorlevel 1 (
  echo  [HATA] notebooklm kurulu degil: Repo Kurulum ^> NotebookLM
  goto :hata
)
set "TAR="
for %%D in ("%ProgramFiles%\Google\Chrome\Application\chrome.exe" "%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe" "%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe") do if exist "%%~D" set "TAR=chrome"
if defined TAR goto :giris
for %%D in ("%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe" "%ProgramFiles%\Microsoft\Edge\Application\msedge.exe") do if exist "%%~D" set "TAR=msedge"
if defined TAR goto :giris
echo  Chrome ya da Edge bulunamadi; tarayici indiriliyor (~170 MB)...
set "ARACLAR="
for /f "usebackq delims=" %%T in (`uv tool dir`) do set "ARACLAR=%%T"
"%ARACLAR%\notebooklm-py\Scripts\python.exe" -m playwright install chromium
if errorlevel 1 goto :hata
set "TAR=chromium"

:giris
set "SURE=600"
if defined REPOKURULUM_NB_SURE set "SURE=%REPOKURULUM_NB_SURE%"
echo.
echo  Tarayici aciliyor (%TAR%). Acilan pencerede %HESAP% ile Google'a giris yap.
echo  Giris algilaninca kendiliginden kapanir. Bu pencereyi kapatma.
echo.
notebooklm login --master-token --account "%HESAP%" --browser %TAR% --browser-timeout %SURE%
if errorlevel 1 goto :hata
echo.
echo  Baglanti deneniyor...
notebooklm auth check --test
if errorlevel 1 goto :hata
echo.
echo  NotebookLM baglandi.
endlocal & exit /b 0

:hata
echo.
echo  NotebookLM girisi tamamlanamadi. Yukaridaki yazinin ekran goruntusunu gonder.
if not defined REPOKURULUM_NB_SURE pause
endlocal & exit /b 1
