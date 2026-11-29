@echo off
cd /d "%~dp0"
echo Amadban offline install...
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0install\Run-Install.ps1" -BundleRoot "%~dp0."
if errorlevel 1 (
  echo.
  echo Install FAILED. Check the error above.
  if exist "%ProgramData%\Amadban\install.log" echo Log: "%ProgramData%\Amadban\install.log"
  if /i not "%~1"=="--no-pause" pause
  exit /b 1
)
echo.
echo OK. Open the Local or LAN URL printed above.
if /i not "%~1"=="--no-pause" pause
exit /b 0
