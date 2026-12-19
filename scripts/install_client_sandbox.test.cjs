const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const {spawnSync}=require('node:child_process');
const {install,options}=require('./install_client_sandbox.cjs');

function fixture(override={}) {
    const id='00D000000000001AAA',actor='operator@example.invalid',calls=[],messages=[];let assigned=false;
    const sf=async(args,stage)=>{
        calls.push({args,stage});
        if(Object.hasOwn(override,stage))return override[stage];
        if(stage==='Conexión')return {alias:'client',username:actor,id,connectedStatus:'Connected'};
        assert.equal(args[args.indexOf('--target-org')+1],actor);
        if(args[0]==='data'){
            const records=stage==='Verificación del sandbox'?[{Id:id,IsSandbox:true}]:stage==='Validación del administrador'?[{Id:'005000000000001AAA',Username:args[3].includes('rh@example.invalid')?'rh@example.invalid':actor,UserType:'Standard',IsActive:true}]:stage==='Validación del permiso RH'?[{Id:'0PS000000000001AAA'}]:assigned?[{Id:'synthetic-assignment'}]:[];
            return {records,totalSize:records.length,done:true};
        }
        if(args[0]==='project')return {done:true,success:true,status:'Succeeded',numberComponentErrors:0};
        assert.deepEqual(args.slice(0,5),['org','assign','permset','--name','HR_Admin_PS']);assigned=true;return {};
    };
    return {calls,messages,run:args=>install(args,sf,message=>messages.push(message))};
}
const args=['--target-org','client'];
test('default admin, one role, idempotent and no seed',async()=>{const f=fixture();assert.equal((await f.run(args)).assigned,true);assert.equal((await f.run(args)).assigned,false);assert.equal(f.calls.filter(c=>c.stage==='Asignación de Administración RH').length,1);const deploy=f.calls.find(c=>c.args[0]==='project').args;assert.deepEqual(deploy.slice(0,5),['project','deploy','start','--source-dir','force-app']);assert.ok(!f.calls.some(c=>c.args.includes('apex')||c.args.includes('login')));assert.ok(!f.messages.join(' ').includes('@'));});
test('alternate admin is explicit, never becomes org target',async()=>{const f=fixture();await f.run([...args,'--admin-user','rh@example.invalid']);const grant=f.calls.find(c=>c.stage==='Asignación de Administración RH').args;assert.equal(grant[grant.indexOf('--on-behalf-of')+1],'rh@example.invalid');});
test('rejects production, substituted org, inactive user and incomplete reads before deploy',async()=>{for(const [stage,records] of [['Verificación del sandbox',[{Id:'00D000000000001AAA',IsSandbox:false}]],['Verificación del sandbox',[{Id:'00D000000000002AAA',IsSandbox:true}]],['Validación del administrador',[{Id:'005000000000001AAA',Username:'operator@example.invalid',UserType:'Guest',IsActive:true}]],['Validación del administrador',[{Id:'005000000000001AAA',Username:'operator@example.invalid',UserType:'Standard',IsActive:false}]]]){const f=fixture({[stage]:{done:true,totalSize:records.length,records}});await assert.rejects(f.run(args));assert.ok(!f.calls.some(c=>c.args[0]==='project'));}const f=fixture({'Verificación del sandbox':{records:[],done:false,totalSize:1}});await assert.rejects(f.run(args),/incompleta/);});
test('never grants after failed deployment or reports success on missing postcondition',async()=>{const broken=fixture({'Despliegue de metadata':{status:'Failed',success:false}});await assert.rejects(broken.run(args),/no acreditado/);assert.ok(!broken.calls.some(c=>c.stage==='Asignación de Administración RH'));const lost=fixture({'Comprobación de acceso':{records:[],done:true,totalSize:0}});await assert.rejects(lost.run(args),/no se acreditó/);});
test('does not accept an implicit target or extra flags',()=>{for(const value of [[],['--admin-user','a@example.invalid'],['--target-org','--json'],[...args,'--seed','true'],[...args,...args],['--target-org','invalid & command']])assert.throws(()=>options(value));});

test('one-command entry uses isolated sf, noninteractive flags and no demo phase',()=>{
    const temporary=fs.mkdtempSync(path.join(os.tmpdir(),'rh-client-ci-'));
    try{
        const source=`const fs=require('node:fs'),path=require('node:path'),a=require('node:assert/strict');
const args=process.argv.slice(2);a.equal(args.pop(),'--json');for(const [key,value] of Object.entries({CI:'true',SF_USE_PROGRESS_BAR:'false',GIT_TERMINAL_PROMPT:'0'}))a.equal(process.env[key],value);
const state=path.join(process.env.RH_FAKE_ROOT,'assigned');const id='00D000000000001AAA',username='ci@example.invalid';let result;
if(args[0]==='org'&&args[1]==='display'){a.deepEqual(args,['org','display','--target-org','client']);result={alias:'client',username,id,connectedStatus:'Connected',accessToken:'fixture-private-value'};}
else{a.equal(args[args.indexOf('--target-org')+1],username);if(args[0]==='data'){const soql=args[args.indexOf('--query')+1];let records;if(soql.includes(' FROM Organization '))records=[{Id:id,IsSandbox:true}];else if(soql.includes(' FROM User '))records=[{Id:'005000000000001AAA',Username:username,UserType:'Standard',IsActive:true}];else if(soql.includes(' FROM PermissionSet '))records=[{Id:'0PS000000000001AAA'}];else{a.ok(soql.includes(' FROM PermissionSetAssignment '));records=fs.existsSync(state)?[{Id:'fixture'}]:[];}result={done:true,totalSize:records.length,records};}
else if(args[0]==='project'){a.deepEqual(args.slice(0,5),['project','deploy','start','--source-dir','force-app']);a.equal(path.basename(process.cwd()),path.basename(process.env.RH_REPO));result={done:true,success:true,status:'Succeeded',numberComponentErrors:0};}
else{a.deepEqual(args,['org','assign','permset','--name','HR_Admin_PS','--on-behalf-of',username,'--target-org',username]);a.ok(!fs.existsSync(state));fs.writeFileSync(state,'ok');result={};}}
process.stdout.write(JSON.stringify({status:0,result}));`;
        if(process.platform==='win32'){
            const pkg=path.join(temporary,'node_modules','@salesforce','cli');fs.mkdirSync(path.join(pkg,'bin'),{recursive:true});
            fs.writeFileSync(path.join(temporary,'sf.cmd'),'@exit /b 99\r\n');fs.writeFileSync(path.join(pkg,'package.json'),JSON.stringify({name:'@salesforce/cli',bin:{sf:'bin/run.js'}}));fs.writeFileSync(path.join(pkg,'bin','run.js'),source);
        }else{fs.writeFileSync(path.join(temporary,'sf'),`#!${process.execPath}\n${source}`,{mode:0o700});}
        const env=Object.fromEntries(Object.entries(process.env).filter(([key])=>key.toUpperCase()!=='PATH'));
        Object.assign(env,{PATH:temporary,RH_FAKE_ROOT:temporary,RH_REPO:path.resolve(__dirname,'..'),CI:'true',SF_USE_PROGRESS_BAR:'false',GIT_TERMINAL_PROMPT:'0'});
        for(const expected of ['asignado y verificado','ya asignado']){const run=spawnSync(process.execPath,[path.join(__dirname,'install_client_sandbox.cjs'),...args],{env,stdio:['ignore','pipe','pipe'],encoding:'utf8'});assert.equal(run.status,0,run.stderr);assert.ok(run.stdout.includes(expected));assert.doesNotMatch(run.stdout+run.stderr,/fixture-private-value|ci@example\.invalid|00D000/);}
    }finally{fs.rmSync(temporary,{recursive:true,force:true});}
});