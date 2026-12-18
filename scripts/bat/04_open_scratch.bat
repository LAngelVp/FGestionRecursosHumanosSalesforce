@echo off
setlocal
cd /d "%~dp0..\.." || exit /b 1
call "%~dp0_verify_scratch.bat" || exit /b 1
call sf org open -o ScrathPracticas
exit /b %errorlevel%