const fs = require('node:fs');
const path = require('node:path');
const { execFile, execFileSync } = require('node:child_process');

const root = path.resolve(__dirname, '..');
const adminSet = 'HR_Admin_PS';
const environment = { ...process.env, CI:'true', SF_USE_PROGRESS_BAR:'false', GIT_TERMINAL_PROMPT:'0', FORCE_COLOR:'0', SF_DISABLE_TELEMETRY:'true' };
const usage = 'Uso: node scripts/install_client_sandbox.cjs --target-org <alias> [--admin-user <username>]';

function options(args) {
    const values = new Map();
    for (let index=0; index<args.length; index+=2) {
        const key=args[index], value=args[index+1];
        if (!['--target-org','--admin-user'].includes(key) || !value || value.startsWith('-') || values.has(key)) throw Error(usage);
        values.set(key,value);
    }
    const alias=values.get('--target-org'), admin=values.get('--admin-user');
    if (!alias || !/^[a-z\d][a-z\d_.-]*$/i.test(alias) || (admin && !validUsername(admin))) throw Error(usage);
    return {alias,admin};
}
function validUsername(value) {
    return typeof value==='string' && value.length<=80 && /^[^\s@\x00-\x1f\x7f]+@[^\s@\x00-\x1f\x7f]+$/.test(value) && !value.startsWith('-');
}
function salesforceId(value,prefix) { return typeof value==='string' && /^(?:[A-Za-z0-9]{15}|[A-Za-z0-9]{18})$/.test(value) && value.startsWith(prefix); }
function literal(value) { return "'"+value.replace(/\\/g,'\\\\').replace(/'/g,"\\'")+"'"; }
function cliEntry() {
    if (process.platform!=='win32') return {bin:'sf',prefix:[]};
    const where=path.join(process.env.SystemRoot,'System32','where.exe');
    let paths;
    try { paths=execFileSync(where,['sf'],{encoding:'utf8',stdio:['ignore','pipe','ignore'],env:environment}).trim().split(/\r?\n/); } catch { paths=[]; }
    for (const candidate of paths) {
        if (!path.isAbsolute(candidate) || path.dirname(candidate).toLowerCase()===process.cwd().toLowerCase()) continue;
        if (path.extname(candidate).toLowerCase()==='.exe') return {bin:candidate,prefix:[]};
        const dir=path.dirname(candidate);
        for (const pkg of [path.join(dir,'node_modules/@salesforce/cli'),path.resolve(dir,'../client'),path.resolve(dir,'..')]) {
            const manifest=path.join(pkg,'package.json');
            if (!fs.existsSync(manifest)) continue;
            const data=JSON.parse(fs.readFileSync(manifest,'utf8'));
            if (data.name!=='@salesforce/cli' || typeof data.bin?.sf!=='string') continue;
            const script=path.resolve(pkg,data.bin.sf);
            if (fs.existsSync(script)) return {bin:fs.existsSync(path.join(dir,'node.exe'))?path.join(dir,'node.exe'):process.execPath,prefix:[script]};
        }
    }
    throw Error('No se encontró una instalación compatible de Salesforce CLI (sf).');
}
function runner() {
    const {bin,prefix}=cliEntry();
    return (args,stage)=>new Promise((resolve,reject)=>{
        const start=Date.now();
        const progress=setInterval(()=>console.log(`${stage}: en curso (${Math.floor((Date.now()-start)/1000)} s)`),3000);
        const child=execFile(bin,[...prefix,...args,'--json'],{cwd:root,env:environment,windowsHide:true,encoding:'utf8',maxBuffer:48*1024*1024},(error,stdout)=>{
            clearInterval(progress);let envelope;
            try { envelope=JSON.parse(stdout); } catch { reject(Error(`${stage}: la CLI no devolvió un resultado verificable.`));return; }
            if (error || envelope.status!==0) {
                const code=typeof envelope.name==='string' && /^[A-Z][A-Za-z0-9_]{1,63}$/.test(envelope.name)?` (${envelope.name})`:'';
                reject(Error(`${stage}: operación rechazada${code}. Compruebe conexión, licencia y permisos del operador.`));return;
            }
            resolve(envelope.result);
        });
        child.stdin.end();
    });
}

async function install(args, sf, log=console.log) {
    const {alias,admin}=options(args);
    const run=sf||runner();
    const auth=await run(['org','display','--target-org',alias],'Conexión');
    if (!auth || auth.alias!==alias || auth.connectedStatus!=='Connected' || !validUsername(auth.username) || !salesforceId(auth.id,'00D')) throw Error('No se verificó la identidad conectada del alias.');
    const canonical=auth.username, orgId=auth.id.slice(0,15), target=['--target-org',canonical];
    async function query(statement,stage) {
        const result=await run(['data','query','--query',statement,...target],stage);
        if (!Array.isArray(result?.records) || result.done!==true || result.totalSize!==result.records.length) throw Error(`${stage}: lectura incompleta.`);
        return result.records;
    }
    async function verifySandbox(){
        const org=await query('SELECT Id, IsSandbox FROM Organization LIMIT 1','Verificación del sandbox');
        if(org.length!==1 || org[0].IsSandbox!==true || !salesforceId(org[0].Id,'00D') || org[0].Id.slice(0,15)!==orgId) throw Error('Destino rechazado: debe ser el sandbox autenticado, no producción ni una Developer Edition.');
    }
    await verifySandbox();
    const username=admin||canonical;
    async function resolveAdmin(){
        const records=await query(`SELECT Id, Username, IsActive, UserType FROM User WHERE Username = ${literal(username)} LIMIT 2`,'Validación del administrador');
        if(records.length!==1 || !salesforceId(records[0].Id,'005') || records[0].IsActive!==true || records[0].UserType!=='Standard' || records[0].Username?.toLowerCase()!==username.toLowerCase()) throw Error('El administrador debe ser un usuario interno activo del sandbox.');
        return records[0];
    }
    const person=await resolveAdmin();
    log('Sandbox y administrador verificados. Desplegando force-app sin datos de demostración.');
    const deployed=await run(['project','deploy','start','--source-dir','force-app',...target,'--wait','60'],'Despliegue de metadata');
    if(deployed?.status!=='Succeeded'||deployed.success!==true||deployed.done!==true||deployed.numberComponentErrors!==0) throw Error('Despliegue no acreditado. No se asignaron permisos.');
    await verifySandbox();
    if((await resolveAdmin()).Id!==person.Id) throw Error('Cambió el administrador durante la instalación. No se asignaron permisos.');
    const sets=await query(`SELECT Id FROM PermissionSet WHERE Name = ${literal(adminSet)} AND NamespacePrefix = null AND IsOwnedByProfile = false LIMIT 2`,'Validación del permiso RH');
    if(sets.length!==1||!salesforceId(sets[0].Id,'0PS')) throw Error('No se pudo identificar el único permiso de Administración RH.');
    const direct=`SELECT Id FROM PermissionSetAssignment WHERE AssigneeId = ${literal(person.Id)} AND PermissionSetId = ${literal(sets[0].Id)} AND PermissionSetGroupId = null AND IsActive = true LIMIT 2`;
    const prior=await query(direct,'Asignación previa');
    if(prior.length>1) throw Error('Asignación ambigua. No se modificaron permisos.');
    if(!prior.length) await run(['org','assign','permset','--name',adminSet,'--on-behalf-of',person.Username,...target],'Asignación de Administración RH');
    if((await query(direct,'Comprobación de acceso')).length!==1) throw Error('Metadata desplegada, pero no se acreditó HR_Admin_PS. Revise licencia y permisos de asignación.');
    log(`${adminSet}: ${prior.length?'ya asignado':'asignado y verificado'}. Sin seed, empleados ni tablets de ejemplo.`);
    log('Abra Recursos humanos → Configuración RH → Arranque y automatizaciones. Desde allí inicialice el espacio y gestione roles, sucursales, turnos, branding y tablets.');
    return {assigned:!prior.length};
}

if(require.main===module) install(process.argv.slice(2)).catch(error=>{console.error(error.message);process.exitCode=1;});
module.exports={install,options,runner};