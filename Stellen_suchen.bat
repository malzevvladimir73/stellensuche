@echo off
chcp 65001 >nul
title Stellensuche
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0stellensuche\Stellensuche.ps1"
if errorlevel 1 (
    echo.
    pause
    exit /b 1
)
echo.
echo   Die Liste wird jetzt im Browser geoeffnet ...
start "" "%~dp0Stellenliste.html"
timeout /t 5 >nul
