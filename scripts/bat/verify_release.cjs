const fs = require('node:fs');
const path = require('node:path');
const { execFile } = require('node:child_process');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '../..');
const source = path.join(root, 'force-app/main/default');
const bats = { '01':'01_deploy_scratch.bat', '02':'02_assign_permsets.bat', '03':'03_run_tests.bat', '05':'05_seed_demo_data.bat' };
const release = ['01','02','03','05','05'];
const requested = process.argv.slice(2);
const jobs = requested.length ? requested : release;
if (jobs.includes('05')) assert.deepEqual(jobs, release);
const classes = fs.readdirSync(path.join(source, 'classes'), {withFileTypes:true}).filter(folder => folder.isDirectory() && !['tests','interfaces'].includes(folder.name)).flatMap(folder => fs.readdirSync(path.join(source, 'classes', folder.name))).filter(name => /^HR_.*\.cls$/.test(name)).map(name => name.slice(0,-4));
const triggers = fs.readdirSync(path.join(source,'triggers')).filter(name=>name.endsWith('.trigger')).map(name=>name.slice(0,-8));
function runBat(job) {
    console.log(`BAT ${job}: iniciado`);
    const started = Date.now();
    const progress = setInterval(() => console.log(`BAT ${job}: en curso (${Math.floor((Date.now()-started)/1000)} s)`), 3000);
    return new Promise(resolve => {
        const child = execFile('cmd.exe', ['/d','/c',`scripts\\bat\\${bats[job]}`], {cwd:root,windowsHide:true,encoding:'utf8',maxBuffer:32*1024*1024,env:{...process.env,CI:'true',SF_USE_PROGRESS_BAR:'false',GIT_TERMINAL_PROMPT:'0',FORCE_COLOR:'0',HR_RELEASE_JSON:'1',HR_RETIRE_KIOSK_TRANSPORT:'0'}}, (error, stdout, stderr) => {
            clearInterval(progress);
            resolve({error, stdout, stderr, status:error ? (Number.isInteger(error.code) ? error.code : 1) : 0});
        });
        child.stdin.end();
    });
}
async function main() {
for (const [index, job] of jobs.entries()) {
    assert.ok(Object.hasOwn(bats, job));
    const result = await runBat(job);
    const text = ((result.stdout||'')+'\n'+(result.stderr||'')).replace(/\x1b\[[0-?]*[ -/]*[@-~]/g,'');
    console.log(`BAT ${job}: ${result.status}`);
    let deploy;
    if(job==='01'){
        try{deploy=JSON.parse(result.stdout.trim());}catch{if(result.status===0)throw Error('BAT 01: respuesta de despliegue no verificable');}
        if(result.status!==0&&deploy){
            const failures=deploy.result?.details?.componentFailures||deploy.data?.details?.componentFailures||[];
            for(const issue of [failures].flat().slice(0,30))console.error(`${issue.componentType||''} ${issue.fullName||''}: ${issue.problem||''}`.replace(/https?:\/\/\S+|[\w.%+-]+@[\w.-]+|\b[\da-zA-Z]{15}(?:[\da-zA-Z]{3})?\b/g,'[omitido]').slice(0,450));
            if(deploy.name&&/^[\w.]+$/.test(deploy.name))console.error('CLI:',deploy.name);
        }
    }
    if(result.status!==0) {
        for(const safe of ['Destino o conexion no verificados.','Destino no autorizado: no se pudo acreditar una org de practicas.','ECONNRESET','ETIMEDOUT','ENOTFOUND','ECONNREFUSED','ENOBUFS','EACCES','ENOENT','INVALID_SESSION_ID','REQUEST_LIMIT_EXCEEDED','Failed to refresh auth token'])if(text.includes(safe)||result.error?.code===safe)console.error(safe);
        for(const match of text.matchAll(/\bError\s*\(([A-Za-z0-9_]{2,64})\)/g))console.error('CLI:',match[1]);
        const diagnostics=text.split(/[\r\n]+/).filter(line=>/[│|]\s*(?:ApexClass|CustomObject|CustomField|PermissionSet|LightningComponentBundle|ApexTrigger|CustomTab|CustomMetadata|FlexiPage|CustomApplication|Flow|SharingCriteriaRule|SharingRules|Group|ValidationRule|NamedCredential|ExternalCredential)\s*[│|]|HR_\w+_Test\.\w+\s+Fail|Class\.HR_\w+.*line \d+|Seed no completado/i.test(line));
        for(const line of [...new Set(diagnostics)].slice(0,40))console.error(line.replace(/\b[\w.%+-]+@[\w.-]+\b|\b[A-Za-z0-9]{15}(?:[A-Za-z0-9]{3})?\b/g,'[omitido]').trim().slice(0,460));
        process.exit(result.status||1);
    }
    if(job==='01'){if(deploy){const d=deploy.result;assert.equal(deploy.status,0);assert.equal(d.status,'Succeeded');assert.equal(d.success,true);assert.equal(d.done,true);assert.ok(Number.isInteger(d.numberComponentsTotal)&&d.numberComponentsTotal>0);assert.equal(d.numberComponentsDeployed,d.numberComponentsTotal);console.log(`Succeeded ${d.numberComponentsDeployed}/${d.numberComponentsTotal}`);}else{assert.match(text,/\bSucceeded\b/);console.log('Succeeded', [...text.matchAll(/([\d,]+\/[\d,]+)\s*\(100%\)/g)].at(-1)?.[1]||'');}}
    if(job==='03'){
        assert.match(text,/Outcome\s+Passed/);assert.match(text,/Pass Rate\s+100%/);
        const coverage=new Map([...text.matchAll(/^\s*(HR_\w+)\s+(\d+)%/gm)].map(match=>[match[1],Number(match[2])]));
        for(const name of [...classes,...triggers])assert.ok(coverage.has(name),`Sin cobertura: ${name}`);
        console.log('Pruebas:',text.match(/Tests Ran\s+(\d+)/)?.[1],'; org:',text.match(/Org Wide Coverage\s+(\d+%)/)?.[1],'; clases:',classes.length,'mínimo',Math.min(...classes.map(name=>coverage.get(name))),'; triggers:',triggers.length,'mínimo',Math.min(...triggers.map(name=>coverage.get(name))));
        for(const name of classes)assert.ok(coverage.get(name)>=85,`${name}: ${coverage.get(name)}%`);
    }
    if(job==='05'){const marker=text.split(/\r?\n/).map(line=>line.trim()).filter(line=>['Presentacion verificada; politica base creada.','Presentacion creada y verificada.','Presentacion verificada sin escrituras.'].includes(line));assert.equal(marker.length,1);if(index===release.length-1)assert.equal(marker[0],'Presentacion verificada sin escrituras.');console.log(marker[0]);}
}
}
main().catch(error => { console.error(error.message); process.exitCode=1; });