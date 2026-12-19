@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -File "%~dp0src\Start-PC-Care.ps1"
if errorlevel 1 (
  echo.
  echo PC Care did not start successfully. Check the error above and the README.
  pause
)
endlocal
