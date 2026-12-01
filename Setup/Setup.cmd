@echo off
rem Installe RD Browser sur ce PC (copie locale + démarrage à la connexion).
rem RD_Bar.ps1 est dans le dossier RD Browser, juste au-dessus de ce dossier Setup.
for %%I in ("%~dp0..") do set "RDB=%%~fI"
if "%RDB:~-1%"=="\" set "RDB=%RDB%."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%RDB%\RD_Bar.ps1" -Install -SourceDir "%RDB%"
echo.
pause
