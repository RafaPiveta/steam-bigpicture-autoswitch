@echo off
if not exist "%~dp0BigPictureAutoSwitch.ps1" (
  echo Extract the whole ZIP to a folder before running this file.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0BigPictureAutoSwitch.ps1" -Uninstall
pause
