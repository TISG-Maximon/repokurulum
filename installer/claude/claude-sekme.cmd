@echo off
REM repokurulum
setlocal EnableExtensions
set "PATH=%PATH%;%USERPROFILE%\.local\bin;%APPDATA%\npm"
set "AYAR=%LOCALAPPDATA%\RepoKurulum"
set "HESAP=%~1"
if not defined HESAP if exist "%AYAR%\son-hesap.txt" set /p HESAP=<"%AYAR%\son-hesap.txt"
if not defined HESAP set "HESAP=ana"
set "KLASOR="
if exist "%AYAR%\son-klasor.txt" set /p KLASOR=<"%AYAR%\son-klasor.txt"
if not defined KLASOR set "KLASOR=%USERPROFILE%"
if not exist "%KLASOR%\" set "KLASOR=%USERPROFILE%"
set "HBETIK=%USERPROFILE%\.claude\repokurulum-hesap.ps1"
set "PROFIL="
if exist "%HBETIK%" for /f "usebackq delims=" %%P in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%HBETIK%" -Ad "%HESAP%"`) do set "PROFIL=%%P"
if defined PROFIL (set "CLAUDE_CONFIG_DIR=%PROFIL%") else (set "CLAUDE_CONFIG_DIR=")
cd /d "%KLASOR%"
title Claude - %HESAP%
echo  Hesap: %HESAP%   Klasor: %KLASOR%
echo  Baska klasor icin sekme menusunden "Claude (klasor sec)" profilini ac.
echo.
if "%CLAUDEAC_KURU%"=="1" (echo KURU CALISMA: claude HESAP=%HESAP% KLASOR=%KLASOR% & exit /b 0)
call claude
echo.
echo  Claude kapandi. Yeni konusma icin: claude   ^|   bu sekmeyi kapatmak icin: exit
endlocal & set "CLAUDE_CONFIG_DIR=%CLAUDE_CONFIG_DIR%" & set "PATH=%PATH%"
