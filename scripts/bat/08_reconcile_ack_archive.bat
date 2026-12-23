@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0..\.." || exit /b 1
if not "%~1"=="" exit /b 1
call "%~dp007_prepare_private_ack.bat" --status || exit /b 1
node "%~dp0reconcile_ack_archive.cjs"
exit /b %errorlevel%