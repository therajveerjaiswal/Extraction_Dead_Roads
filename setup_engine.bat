@echo off
rem Downloads Godot 3.6.3 once and imports the game files. Used by PLAY.bat and BUILD_EXE.bat.
cd /d "%~dp0"
set "GODOT=engine\Godot_v3.6.3-stable_win64.exe"
if exist "%GODOT%" goto import
if not exist engine mkdir engine
type nul > engine\.gdignore
echo Downloading the Godot engine from godotengine.org (first run only)...
curl -L --fail -o engine\godot.zip "https://downloads.godotengine.org/?version=3.6.3&flavor=stable&slug=win64.exe.zip&platform=windows.64"
if errorlevel 1 goto nodownload
tar -xf engine\godot.zip -C engine
if not exist "%GODOT%" goto nodownload
del engine\godot.zip

:import
if exist .import\imported.ok exit /b 0
echo.
echo FIRST RUN: the Godot editor will open and import the models and sounds.
echo Wait until the progress bars are finished, then CLOSE the editor window.
echo.
pause
start /wait "" "engine\Godot_v3.6.3-stable_win64.exe" --path . --editor
if not exist .import mkdir .import
echo ok> .import\imported.ok
exit /b 0

:nodownload
echo Download failed. Check your internet connection and run this again.
pause
exit /b 1
