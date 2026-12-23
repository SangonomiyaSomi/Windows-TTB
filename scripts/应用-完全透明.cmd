@echo off
setlocal
rem Apply a fully transparent taskbar (alpha 00).
set "EXE=%~dp0..\bin\TaskbarClear.exe"
if exist "%EXE%" goto run
echo TaskbarClear.exe not found: "%EXE%"
pause
exit /b 1
:run
start "" /wait "%EXE%" clear 00000000
