@echo off
setlocal
rem Apply acrylic taskbar: AABBGGRR = 99 20 20 20 (60% dark tint).
set "EXE=%~dp0..\bin\TaskbarClear.exe"
if exist "%EXE%" goto run
echo TaskbarClear.exe not found: "%EXE%"
pause
exit /b 1
:run
start "" /wait "%EXE%" acrylic 99202020
