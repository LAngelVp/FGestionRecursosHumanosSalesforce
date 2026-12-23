const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const assert=require('node:assert/strict');
const {runner}=require('../install_client_sandbox.cjs');

async function reconcile(){
    const run=runner(),work=fs.mkdtempSync(path.join(os.tmpdir(),'hr-ack-history-')),file=path.join(work,'page.apex');
    async function pass(verifyOnly){
        let cursor=null,examined=0,written=0;const seen=new Set();
        for(;;){
            if(cursor!==null)assert.match(cursor,/^[A-Za-z0-9]{18}$/);
            const literal=cursor===null?'null':`(Id)'${cursor}'`;
            fs.writeFileSync(file,`Id cursor=${literal}; Integer before=Limits.getDmlStatements();\n`+
                `Map<String,Object> page=HR_CompanyPolicyService.reconcilePage(cursor,${verifyOnly});\n`+
                `Map<String,Object> checked=HR_CompanyPolicyService.reconcilePage(cursor,true);\n`+
                `if((Integer)checked.get('missing')!=0 || checked.get('cursor')!=page.get('cursor') || checked.get('examined')!=page.get('examined') || (${verifyOnly} && Limits.getDmlStatements()!=before)){throw HR_Exception.invalidConfig();}\n`+
                `System.debug(LoggingLevel.INFO,'HR10_PAGE='+JSON.serialize(page));\n`,{encoding:'utf8',mode:0o600});
            const result=await run(['apex','run','--file',file,'-o','ScrathPracticas'],'Archivo');
            const markers=[...String(result?.logs||'').matchAll(/\|USER_DEBUG\|\[\d+\]\|INFO\|HR10_PAGE=(\{[^\r\n]+\})\r?$/gm)];
            if(result?.success!==true||result.compiled!==true||markers.length!==1)throw Error('Pagina sin evidencia verificable.');
            const page=JSON.parse(markers[0][1]);for(const field of ['examined','missing','written'])assert.ok(Number.isSafeInteger(page[field])&&page[field]>=0&&page[field]<=page.examined);
            assert.equal(typeof page.done,'boolean');if(verifyOnly)assert.ok(page.missing===0&&page.written===0);
            examined+=page.examined;written+=page.written;if(page.done)break;
            assert.ok(page.examined>0&&typeof page.cursor==='string'&&!seen.has(page.cursor));cursor=page.cursor;seen.add(cursor);
        }
        return {examined,written};
    }
    try{const first=await pass(false),second=await pass(true);assert.equal(second.examined,first.examined);console.log(`Archivo: ${first.examined} examinados, ${first.written} copias; verificacion: ${second.examined} examinados, ${second.written} escrituras.`);}
    finally{fs.rmSync(work,{recursive:true,force:true});}
}
reconcile().catch(error=>{console.error(error.name==='AssertionError'?'Contrato de reconciliacion incumplido.':error.message);process.exitCode=1;});