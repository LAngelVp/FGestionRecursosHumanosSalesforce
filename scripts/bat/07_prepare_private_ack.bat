@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0..\.." || exit /b 1
if not "%~2"=="" exit /b 1
if not "%~1"=="" if not "%~1"=="--status" exit /b 1
call "%~dp0_verify_scratch.bat" ScrathPracticas || exit /b 1
node "%~dp0ack_private_schema.cjs" %~1
exit /b %errorlevel%