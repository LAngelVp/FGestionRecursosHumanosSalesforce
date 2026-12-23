@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0..\.." || exit /b 1
if not "%~1"=="" exit /b 1
call "%~dp0_verify_scratch.bat" ScrathPracticas || exit /b 1
node "%~dp0import_volume.cjs"
exit /b %errorlevel%