@echo off
setlocal
cd /d "%~dp0..\.." || exit /b 1
call "%~dp0_verify_scratch.bat" || exit /b 1
call sf project deploy start --source-dir force-app -o ScrathPracticas --wait 60
exit /b %errorlevel%