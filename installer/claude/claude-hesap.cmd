@echo off
REM repokurulum
setlocal EnableExtensions
set "BETIK=%USERPROFILE%\.claude\repokurulum-hesap.ps1"
set "AD=%~1"
if /i "%AD%"=="gecis" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%USERPROFILE%\.claude\repokurulum-gecis.ps1" -Mod Ayar -Deger "%~2" -Esik "%~3"
  exit /b
)
if not defined AD (
  echo.
  echo  Kayitli hesaplar:
  for /f "usebackq delims=" %%H in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%BETIK%" -Liste`) do echo    - %%H
  echo.
  set /p AD= Hesap adi ^(yeni ad yazarsan yeni hesap olusur^):
)
if not defined AD exit /b 1
set "PROFIL="
for /f "usebackq delims=" %%P in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%BETIK%" -Ad "%AD%"`) do set "PROFIL=%%P"
if defined PROFIL (
  set "CLAUDE_CONFIG_DIR=%PROFIL%"
) else (
  set "CLAUDE_CONFIG_DIR="
)
if defined PROFIL (title Claude - %AD%) else (title Claude - ana)
echo  Hesap: %AD%   ^(ilk acilista tarayicida bu hesapla giris yap^)
shift
set "ARG="
:arg
if "%~1"=="" goto :calis
set ARG=%ARG% %1
shift
goto :arg
:calis
set "REPOKURULUM_GECIS=%RANDOM%%RANDOM%%RANDOM%1"
call claude%ARG%
if exist "%LOCALAPPDATA%\RepoKurulum\gecis\istek-%REPOKURULUM_GECIS%.json" powershell -NoProfile -ExecutionPolicy Bypass -File "%USERPROFILE%\.claude\repokurulum-gecis.ps1" -Mod Sonra
endlocal
