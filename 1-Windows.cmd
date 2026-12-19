@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Roleg.ps1" -Scope Windows -Mode Menu
set "result=%errorlevel%"
if not "%result%"=="0" echo Feil. Les meldinga ovanfor.
pause
exit /b %result%
