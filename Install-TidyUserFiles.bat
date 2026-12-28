@echo off
setlocal
title Install Tidy User Files

set "SCRIPT=%~dp0Install-TidyUserFiles.ps1"

if not exist "%SCRIPT%" (
  echo [ERROR] Could not find Install-TidyUserFiles.ps1 next to this file.
  echo Expected: %SCRIPT%
  echo.
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
set "EC=%ERRORLEVEL%"

if not "%EC%"=="0" (
  echo.
  echo [ERROR] Installer exited with code %EC%.
  echo Please copy the error message above and share it.
  echo.
  pause
)

endlocal
