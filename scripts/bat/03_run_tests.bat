@echo off
setlocal
cd /d "%~dp0..\.." || exit /b 1
call "%~dp0_verify_scratch.bat" || exit /b 1
call sf apex run test --test-level RunLocalTests --code-coverage --result-format human -o ScrathPracticas --wait 60
exit /b %errorlevel%