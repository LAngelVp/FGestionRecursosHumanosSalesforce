@echo off
setlocal DisableDelayedExpansion
set "CI=true"
set "SF_USE_PROGRESS_BAR=false"
cd /d "%~dp0..\.." || exit /b 1
call "%~dp0_verify_scratch.bat" || exit /b 1
if "%HR_RETIRE_KIOSK_TRANSPORT%"=="1" goto retireKioskTransport
if "%HR_RELEASE_JSON%"=="1" goto jsonDeploy
call sf project deploy start --source-dir force-app -o ScrathPracticas --wait 60
exit /b %errorlevel%

:jsonDeploy
call sf project deploy start --source-dir force-app -o ScrathPracticas --wait 60 --json
exit /b %errorlevel%

:retireKioskTransport
set "work=%TEMP%\rh-kiosk-manifest-%RANDOM%-%RANDOM%"
mkdir "%work%" || exit /b 1
call sf project generate manifest --source-dir force-app --name package --output-dir "%work%"
if errorlevel 1 goto failedManifest
call sf project deploy start --manifest "%work%\package.xml" --pre-destructive-changes "scripts\metadata\retire_kiosk_transport\pre.xml" --post-destructive-changes "scripts\metadata\retire_kiosk_transport\post.xml" -o ScrathPracticas --wait 60
set "rc=%errorlevel%"
del /q "%work%\package.xml"
rmdir "%work%"
exit /b %rc%

:failedManifest
if exist "%work%\package.xml" del /q "%work%\package.xml"
rmdir "%work%"
exit /b 1