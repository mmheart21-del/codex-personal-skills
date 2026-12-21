@echo off
where git >nul 2>&1 || (echo Install Git for Windows first. & pause & exit /b 1)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Sync.ps1" -Setup
if errorlevel 1 (echo Check %%LOCALAPPDATA%%\CodexPersonalSkills\status.txt & pause & exit /b 1)
echo Ready. Reopen Codex.
pause
