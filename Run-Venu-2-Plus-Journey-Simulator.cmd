@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0scripts\Run-Simulator.ps1" -Device venu2plus -Journey %*
if not errorlevel 1 exit /b 0
if /i not "%~1"=="-SmokeTest" pause
exit /b 1
