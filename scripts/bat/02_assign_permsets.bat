@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0..\.." || exit /b 1
call "%~dp0_verify_scratch.bat" || exit /b 1
set "HR_ACTOR="
for /f "delims=" %%U in ('call sf org display user -o ScrathPracticas --json 2^>nul ^| node -e "try{const r=JSON.parse(require('node:fs').readFileSync(0,'utf8'));const id=r.result.id||r.result.userId;if(r.status===0 && /^005[A-Za-z0-9]{12}([A-Za-z0-9]{3})?$/.test(id))console.log(id)}catch{process.exit(1)}"') do set "HR_ACTOR=%%U"
if not defined HR_ACTOR exit /b 1
for %%P in (HR_Admin_PS HR_Nomina_PS HR_Gerente_PS HR_Empleado_PS) do (
  call :ensure %%P
  if errorlevel 1 exit /b 1
)
call sf apex run --file scripts/apex/sync_ack_admins.apex -o ScrathPracticas --json 2>nul | node "%~dp0seed_result.cjs" --ack-admins
exit /b %errorlevel%

:ensure
call :active %~1
if errorlevel 2 exit /b 1
if not errorlevel 1 exit /b 0
call sf org assign permset --name %~1 -o ScrathPracticas --json >nul 2>nul
call :active %~1
exit /b %errorlevel%

:active
call sf data query -q "SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId = '%HR_ACTOR%' AND PermissionSet.Name = '%~1' AND IsActive = true LIMIT 1" -o ScrathPracticas --json 2>nul | node -e "try{const r=JSON.parse(require('node:fs').readFileSync(0,'utf8'));if(r.status!==0 || !Array.isArray(r.result.records))throw Error();process.exit(r.result.records.length===0?1:r.result.records[0].PermissionSet.Name===process.argv[1]?0:2)}catch{process.exit(2)}" %~1
exit /b %errorlevel%