@echo off
setlocal DisableDelayedExpansion
set "CI=true"
if not "%~2"=="" exit /b 1
if not "%~1"=="" if not "%~1"=="ScrathPracticas" exit /b 1
set "HR_VERIFIED_SCRATCH=0"
call sf org display -o ScrathPracticas --json 2>nul | node -e "try{const r=JSON.parse(require('node:fs').readFileSync(0,'utf8')),o=r.result;if(r.status!==0 || o.alias!=='ScrathPracticas' || o.connectedStatus!=='Connected')throw Error();process.exit(o.isScratchOrg===true && o.status==='Active' && Date.parse(o.expirationDate)>Date.now()?2:0)}catch{console.error('Destino o conexion no verificados.');process.exit(1)}"
if errorlevel 3 exit /b 1
if errorlevel 2 (set "HR_VERIFIED_SCRATCH=1") else if errorlevel 1 exit /b 1
call sf data query -q "SELECT OrganizationType, IsSandbox FROM Organization LIMIT 1" -o ScrathPracticas --json 2>nul | node -e "try{const r=JSON.parse(require('node:fs').readFileSync(0,'utf8')),rows=r.result.records;if(r.status!==0 || rows.length!==1)throw Error();const o=rows[0];if(typeof o.IsSandbox!=='boolean' || typeof o.OrganizationType!=='string' || !o.OrganizationType.trim())throw Error();if(o.OrganizationType==='Developer Edition' || o.IsSandbox===true || process.env.HR_VERIFIED_SCRATCH==='1')process.exit(0)}catch{}console.error('Destino no autorizado: no se pudo acreditar una org de practicas.');process.exit(1)"
exit /b %errorlevel%