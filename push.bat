@echo off
cd /d "%~dp0"
git add POROjump push.bat
git commit -m "fix"
git push origin master
pause
