@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0verify-tutorials.ps1" %*
exit /b %ERRORLEVEL%
