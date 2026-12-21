@echo off
setlocal
cd /d "%~dp0"
title SCREW Windows Launcher
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\Start-Screw.ps1"
if errorlevel 1 (
  echo.
  echo SCREW could not start. Read the error above and logs under %%LOCALAPPDATA%%\SCREW\logs.
  pause
  exit /b 1
)
endlocal
