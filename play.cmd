@echo off
rem Starts the game. Double-click. Two people at this screen: keyboard, controllers or phones, in any mix.
for /d %%G in ("%~dp0..\Godot_v4*") do start "" "%%G\%%~nxG.exe" --path "%~dp0." --maximized
