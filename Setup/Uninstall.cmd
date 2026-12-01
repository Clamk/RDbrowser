@echo off
rem Désinstalle RD Browser de ce PC (supprime aussi Mes liens, couleurs et raccourci de ce PC).
rem RD_Bar.ps1 est dans le dossier RD Browser, juste au-dessus de ce dossier Setup.
for %%I in ("%~dp0..") do set "RDB=%%~fI"
if "%RDB:~-1%"=="\" set "RDB=%RDB%."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%RDB%\RD_Bar.ps1" -Uninstall -SourceDir "%RDB%"
echo.
pause
