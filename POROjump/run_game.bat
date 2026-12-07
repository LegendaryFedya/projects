@echo off
setlocal
cd /d "%~dp0"
set "GODOT=%~dp0tools\godot.exe"
if not exist "%GODOT%" (
    for %%f in ("%~dp0tools\Godot*.exe") do (
        echo %%~nxf | findstr /i /c:"_console" >nul || set "GODOT=%%~ff"
    )
)
if not exist "%GODOT%" (
    echo Godot not found. Put godot.exe into tools\ - see README.
    pause
    exit /b 1
)
if not exist "%~dp0.godot\imported" "%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0."
endlocal
