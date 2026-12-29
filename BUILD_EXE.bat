@echo off
rem Makes build\ExtractionDeadRoads.exe, a single file that runs without Godot.
cd /d "%~dp0"
call setup_engine.bat
if errorlevel 1 exit /b 1
if exist engine\windows_64_release.exe goto export
echo Downloading export templates (large file, several hundred MB, first time only)...
curl -L --fail -o engine\templates.tpz "https://downloads.godotengine.org/?version=3.6.3&flavor=stable&slug=export_templates.tpz&platform=templates"
if errorlevel 1 goto failed
tar -xf engine\templates.tpz -C engine templates/windows_64_release.exe
if errorlevel 1 goto failed
move engine\templates\windows_64_release.exe engine\ >nul
del engine\templates.tpz

:export
if not exist build mkdir build
type nul > build\.gdignore
if exist build\ExtractionDeadRoads.exe del build\ExtractionDeadRoads.exe
echo Building the game...
start /wait "" "engine\Godot_v3.6.3-stable_win64.exe" --no-window --path . --export "Windows Desktop" build/ExtractionDeadRoads.exe
if not exist build\ExtractionDeadRoads.exe goto failed
echo Done: build\ExtractionDeadRoads.exe
explorer build
pause
exit /b 0

:failed
echo The build failed. Run PLAY.bat first and check the game starts, then try again.
pause
exit /b 1
