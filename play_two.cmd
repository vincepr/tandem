@echo off
rem Two windows on one PC, already connected: the quickest way to try the game with two people (or two hands). Double-click.
for /d %%G in ("%~dp0..\Godot_v4*") do (
  start "" "%%G\%%~nxG.exe" --path "%~dp0." --resolution 950x534 --position 10,60 -- host name=Ada
  timeout /t 2 /nobreak >nul
  start "" "%%G\%%~nxG.exe" --path "%~dp0." --resolution 950x534 --position 970,60 -- join=127.0.0.1 name=Bo
)
