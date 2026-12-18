@echo off
setlocal
pushd "%~dp0" || exit /b 1
if not defined GODOT (
    where godot4.exe >nul 2>&1 && set "GODOT=godot4.exe"
)
if not defined GODOT (
    where godot.exe >nul 2>&1 && set "GODOT=godot.exe"
)
if not defined GODOT (
    echo Godot 4 not found. Set GODOT to the Godot executable path.
    pause
    popd
    exit /b 1
)
if not exist ".godot\imported\" (
    "%GODOT%" --headless --path . --import
    if errorlevel 1 goto failed
)
"%GODOT%" --path . %*
if errorlevel 1 goto failed
popd
exit /b 0

:failed
popd
pause
exit /b 1
