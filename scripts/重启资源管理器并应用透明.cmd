@echo off
setlocal
rem Restart explorer.exe (fixes WinUI3 drag lag temporarily) and re-apply a fully transparent taskbar without the 1px border line.
rem TaskbarClear.exe is a GUI subsystem binary, so no console window stays open; this cmd window closes immediately.
set "EXE=%~dp0..\bin\TaskbarClear.exe"
if exist "%EXE%" goto run
echo TaskbarClear.exe not found: "%EXE%"
pause
exit /b 1
:run
start "" "%EXE%" restart 00000000 --noline
