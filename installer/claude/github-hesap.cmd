@echo off
REM repokurulum
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%USERPROFILE%\.claude\repokurulum-github.ps1" %*
