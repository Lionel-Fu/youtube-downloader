@echo off
rem ------------------------------------------------------------------
rem ASCII-only launcher.
rem cmd.exe mis-parses batch files that mix chcp 65001 with CJK text
rem (lines get shifted and echoed as "not recognized as a command"),
rem so the whole UI lives in app.ps1 and this file stays pure ASCII.
rem ------------------------------------------------------------------
setlocal

set "PS=powershell"
where pwsh >nul 2>nul && set "PS=pwsh"

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0app.ps1" %*
set "RC=%ERRORLEVEL%"

if "%~1"=="" pause
exit /b %RC%
