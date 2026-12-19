@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Analyse.ps1" -OpenReport
set "result=%errorlevel%"
if not "%result%"=="0" echo Feil. Les meldinga ovanfor.
pause
exit /b %result%
