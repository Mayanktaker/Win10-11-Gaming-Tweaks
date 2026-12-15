@echo off
title Gaming PC Setup
cd /d "%~dp0"
echo ============================================
echo   Gaming PC Setup for Windows 10 / 11
echo   (24H2 / 25H2 / 26H2 ready)
echo ============================================
echo.
echo An Administrator prompt will appear - click Yes.
echo.
echo Open LAN sharing (Everyone share + blank-password logon) is asked at the
start - default is OFF. Answer YES only on a trusted home/office LAN.
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0GamingPC-Setup.ps1"
echo.
echo Finished. Log file: C:\GamingPC-Setup.log
pause
