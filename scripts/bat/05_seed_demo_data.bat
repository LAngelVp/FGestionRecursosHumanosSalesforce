@echo off
setlocal DisableDelayedExpansion
set "CI=true"
cd /d "%~dp0..\.." || exit /b 1
if not "%~1"=="" exit /b 1
call "%~dp0_verify_scratch.bat" ScrathPracticas || exit /b 1
call sf apex run --file scripts/apex/seed_demo_data.apex -o ScrathPracticas --json 2>nul | node -e "try{const r=JSON.parse(require('node:fs').readFileSync(0,'utf8'));if(r.status===0 && r.result.compiled===true && r.result.success===true){console.log('Datos demo verificados.');process.exit(0)}}catch{}console.error('Seed no completado. Compruebe permisos y claves de demostracion.');process.exit(1)"
exit /b %errorlevel%