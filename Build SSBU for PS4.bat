@echo off
rem Double-click me. Builds the SSBU PS4 package from YOUR OWN dump of the game, inside WSL 2 (Ubuntu).
rem Nothing of your game is uploaded anywhere. See README.md and LEGAL.md first.
setlocal
title SSBU for PS4 Pro - builder
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0builder\windows\Build-SSBU-PS4.ps1" %*
echo.
pause
