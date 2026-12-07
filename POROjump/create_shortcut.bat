@echo off
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d='%~dp0'; $s=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $d 'PORO JUMP.lnk')); $s.TargetPath=(Join-Path $d 'run_game.bat'); $s.Arguments=''; $s.WorkingDirectory=$d; $s.Save()"
echo Shortcut created: "%~dp0PORO JUMP.lnk"
pause
