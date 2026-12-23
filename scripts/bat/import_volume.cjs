const {runner}=require('../install_client_sandbox.cjs');
const assert=require('node:assert/strict');
async function probe(){const run=runner(),target=['-o','ScrathPracticas'];
    const org=await run(['org','display',...target],'Destino');assert.ok(org?.alias==='ScrathPracticas'&&org.connectedStatus==='Connected');
    async function clean(){for(const [object,field,prefix] of [['HR_Branch__c','HR_Code__c','PERF-VOL-%'],['HR_Department__c','HR_Code__c','PERF-VOL-%'],['HR_Position__c','HR_Code__c','PERF-VOL-%'],['HR_Employee__c','HR_Employee_Code__c','PERF-VOL-%'],['HR_Import_Code__c','HR_Key__c','%:PERF-VOL-%']]){
        const found=await run(['data','query','--all-rows','-q',`SELECT Id FROM ${object} WHERE ${field} LIKE '${prefix}' LIMIT 1`,...target],'Aislamiento');assert.ok(found.done===true&&found.totalSize===0&&found.records.length===0,'Hay datos de volumen anteriores o residuales; no se borran registros ajenos.');}}
    await clean();try{const result=await run(['apex','run','--file','scripts/apex/probe_import_volume.apex',...target],'Volumen');
        const matches=[...String(result?.logs||'').matchAll(/\|USER_DEBUG\|\[\d+\]\|INFO\|HR11_VOLUME=(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\r?$/gm)];
        assert.ok(result?.compiled===true&&result.success===true&&matches.length===1,'Medicion no verificable.');const [employees,batches,pages,queries,statements,dmlRows,cpu]=matches[0].slice(1).map(Number);assert.equal(employees,200);assert.ok(batches>=2&&pages>=2&&queries>0&&statements>0&&cpu>0);console.log(JSON.stringify({employees,batches,pages,queries,statements,dmlRows,cpuMs:cpu}));
    }finally{await clean();console.log('Sin filas PERF-VOL- visibles, incluida la papelera; sin CSV temporales.');}}
probe().catch(error=>{console.error(error.message);process.exitCode=1;});