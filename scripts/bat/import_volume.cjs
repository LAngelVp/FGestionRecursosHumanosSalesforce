const {runner}=require('../install_client_sandbox.cjs');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
function measure(){
    let output;try{output=execFileSync('cmd.exe',['/d','/c','sf apex run --file scripts/apex/probe_import_volume.apex -o ScrathPracticas --json'],{encoding:'utf8',stdio:['ignore','pipe','pipe'],maxBuffer:32*1024*1024});}catch(failure){output=failure.stdout;}
    let envelope;try{envelope=JSON.parse(output);}catch{throw Error('Volumen: la CLI no devolvió JSON verificable.');}
    const result=envelope.result||envelope.data||{};if(envelope.status===0&&result.compiled===true&&result.success===true)return result;
    const text=JSON.stringify(envelope),known=['LimitException','Apex CPU time limit exceeded','Too many SOQL queries','Apex heap size too large','FIELD_INTEGRITY_EXCEPTION','DmlException','HR_Exception','AuraHandledException','Invalid type','Unexpected token','Variable does not exist','Method does not exist'];
    const facts=known.filter(item=>text.includes(item));for(const hit of text.matchAll(/(?:Class\.HR_[\w.]+|AnonymousBlock(?:\.VolumeProbe\.\w+)?): line \d+|(?:line|linea|línea)\s*[: ]\s*\d+(?:,\s*(?:column|columna)\s*[: ]\s*\d+)?/gi))facts.push(hit[0]);
    const checkpoints=[...String(result.logs||'').matchAll(/\|INFO\|HR_DYNAMIC_STAGE=(setup|branch|department|position|employee|pages)(?::(preview|commit|generate))?\b/g)];if(checkpoints.length)facts.push('etapa '+checkpoints.at(-1).slice(1).filter(Boolean).join(':'));
    for(const entry of result.diagnostic||[]){if(Number.isInteger(entry.lineNumber))facts.push('línea '+entry.lineNumber);}
    throw Error('Volumen no completado: '+[result.compiled===false?'no compilado':null,...new Set(facts)].filter(Boolean).join('; '));
}
async function probe(){const run=runner(),target=['-o','ScrathPracticas'];
    const org=await run(['org','display',...target],'Destino');assert.ok(org?.alias==='ScrathPracticas'&&org.connectedStatus==='Connected');
    async function clean(){for(const [object,field,prefix] of [['HR_Branch__c','HR_Code__c','PERF-VOL-%'],['HR_Department__c','HR_Code__c','PERF-VOL-%'],['HR_Position__c','HR_Code__c','PERF-VOL-%'],['HR_Shift__c','Name','PERF-VOL-%'],['HR_Employee__c','HR_Employee_Code__c','PERF-VOL-%'],['HR_Import_Code__c','HR_Key__c','%:PERF-VOL-%']]){
        const found=await run(['data','query','--all-rows','-q',`SELECT Id FROM ${object} WHERE ${field} LIKE '${prefix}' LIMIT 1`,...target],'Aislamiento');assert.ok(found.done===true&&found.totalSize===0&&found.records.length===0,'Hay datos de volumen anteriores o residuales; no se borran registros ajenos.');}}
    await clean();try{const result=measure();
        const matches=[...String(result?.logs||'').matchAll(/\|USER_DEBUG\|\[\d+\]\|INFO\|HR_DYNAMIC_VOLUME=(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\r?$/gm)];
        assert.ok(result?.compiled===true&&result.success===true&&matches.length===1,'Medicion no verificable.');const [employees,batches,pages,queries,statements,dmlRows,cpu,fields,sensitiveFields]=matches[0].slice(1).map(Number);assert.equal(employees,200);assert.ok(batches>=2&&pages>=2&&queries>0&&statements>0&&cpu>0&&fields>4&&sensitiveFields>=3);console.log(JSON.stringify({employees,batches,pages,queries,statements,dmlRows,cpuMs:cpu,fields,sensitiveFields}));
    }finally{await clean();console.log('Sin filas PERF-VOL- visibles, incluida la papelera; sin CSV temporales.');}}
probe().catch(error=>{console.error(error.message);process.exitCode=1;});