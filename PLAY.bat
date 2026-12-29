@echo off
cd /d "%~dp0"
call setup_engine.bat
if errorlevel 1 exit /b 1
start "" "engine\Godot_v3.6.3-stable_win64.exe" --path .
