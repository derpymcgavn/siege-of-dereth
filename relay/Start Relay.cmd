@echo off
cd /d "%~dp0"
SiegeRelay.exe %*
if errorlevel 1 pause
