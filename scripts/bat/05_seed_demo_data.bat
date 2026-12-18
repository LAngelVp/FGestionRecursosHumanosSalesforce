@echo off
setlocal DisableDelayedExpansion
set "CI=true"
cd /d "%~dp0..\.." || exit /b 1
if not "%~1"=="" exit /b 1
call "%~dp0_verify_scratch.bat" ScrathPracticas || exit /b 1
call sf apex run --file scripts/apex/seed_demo_data.apex -o ScrathPracticas --json 2>nul | node "%~dp0seed_result.cjs"
exit /b %errorlevel%