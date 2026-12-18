@echo off
setlocal EnableExtensions
set "ROOT=%~dp0"

where pwsh >nul 2>nul
if errorlevel 1 (
  echo PowerShell 7 ^(pwsh^) is required. Install it from https://aka.ms/powershell.
  pause
  exit /b 1
)

echo.
echo HDD Recovery Kit - read-only triage
echo.
echo 1. List disks
echo 2. Quick check ^(up to about 2 minutes^)
echo 3. Deep report ^(up to about 5 minutes; no surface scan^)
echo.
set /p "CHOICE=Choose 1, 2, or 3: "

if "%CHOICE%"=="1" (
  pwsh -NoProfile -ExecutionPolicy Bypass -File "%ROOT%scripts\Invoke-DiskTriage.ps1" -Mode List
  pause
  exit /b %errorlevel%
)

if "%CHOICE%"=="2" set "MODE=Quick"
if "%CHOICE%"=="3" set "MODE=Deep"
if not defined MODE (
  echo Invalid choice.
  pause
  exit /b 1
)

set /p "DISK=Enter the Disk Number shown by the list: "
pwsh -NoProfile -ExecutionPolicy Bypass -File "%ROOT%scripts\Invoke-DiskTriage.ps1" -Mode %MODE% -DiskNumber %DISK%
pause
