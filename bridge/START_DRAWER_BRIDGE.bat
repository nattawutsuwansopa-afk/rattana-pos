@echo off
cd /d "%~dp0"
title Rattana POS Hardware Bridge
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0RattanaDrawerBridge.ps1"
pause
