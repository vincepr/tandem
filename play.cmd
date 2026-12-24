@echo off
rem Starts the game in a window. Double-click.
for /d %%G in ("%~dp0..\Godot_v4*") do start "" "%%G\%%~nxG.exe" --path "%~dp0."
