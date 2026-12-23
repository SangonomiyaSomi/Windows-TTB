@echo off
setlocal
set "EXE=%~dp0..\bin\TaskbarClear.exe"
if exist "%EXE%" goto run
echo TaskbarClear.exe not found: "%EXE%"
pause
exit /b 1
:run
start "" /wait "%EXE%" border0
