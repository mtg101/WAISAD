@echo off
rem Plays WAISAD without the debugger (VS Code's "Play WAISAD (no debugger)" task, which imports
rem first; or double-click, after tools\import.bat).
rem Godot's own path: set GODOT, or put it in tools\godot_path.txt (not in git: it's this PC's own).
setlocal
if "%GODOT%"=="" if exist "%~dp0godot_path.txt" set /p GODOT=<"%~dp0godot_path.txt"
if "%GODOT%"=="" goto no_godot
"%GODOT%" --path "%~dp0.." res://scenes/scene_game.tscn -- --pair --front
exit /b 0

:no_godot
echo Where's Godot? Put the full path of its .exe in tools\godot_path.txt, on one line.
pause
exit /b 1
