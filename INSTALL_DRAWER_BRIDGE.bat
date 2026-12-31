@echo off
cd /d "%~dp0"
title Install Rattana POS Hardware Bridge
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_DRAWER_BRIDGE.ps1"
if errorlevel 1 echo Installation did not complete. See the error above.
pause
