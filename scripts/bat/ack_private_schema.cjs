const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const {runner}=require('../install_client_sandbox.cjs');
const target=['--target-org','ScrathPracticas'],object='HR_Employee_Policy_Ack__c';
const fail=message=>{throw Error(message);};
async function prepare(){
    const run=runner();const query=async(statement,additional=[])=>{
        const result=await run(['data','query','--query',statement,...additional,...target],'Preflight');
        if(result?.done!==true||!Array.isArray(result.records)||result.records.length!==result.totalSize)fail('Consulta de preflight incompleta.');return result.records;
    };
    const auth=await run(['org','display',...target],'Destino');if(auth?.alias!=='ScrathPracticas'||auth.connectedStatus!=='Connected')fail('Destino rechazado.');
    const org=await query('SELECT OrganizationType,IsSandbox FROM Organization LIMIT 1');if(org.length!==1||!(org[0].IsSandbox===true||org[0].OrganizationType==='Developer Edition'))fail('No es una org de practicas.');
    const actor=await run(['org','display','user',...target],'Operador'),id=actor?.id||actor?.userId;if(!/^005(?:[a-zA-Z0-9]{12}|[a-zA-Z0-9]{15})$/.test(id))fail('Operador no verificable.');
    const admins=await query(`SELECT Profile.PermissionsModifyAllData FROM User WHERE Id='${id}' LIMIT 1`);if(admins.length!==1||admins[0].Profile?.PermissionsModifyAllData!==true)fail('El preflight exige un operador que pueda ver todas las filas; no se asignaron permisos.');
    async function state(){
        const row=(await query(`SELECT InternalSharingModel,ExternalSharingModel FROM EntityDefinition WHERE QualifiedApiName='${object}' LIMIT 1`))[0];
        const desc=await run(['sobject','describe','--sobject',object,...target],'Relacion');const field=desc?.fields?.find(entry=>entry.name==='HR_Employee__c');
        if(!row||field?.type!=='reference'||field.nillable!==false||field.referenceTo?.length!==1||field.referenceTo[0]!=='HR_Employee__c')fail('Relacion inesperada.');
        if(['Private','ReadWrite'].includes(row.InternalSharingModel)&&row.ExternalSharingModel===row.InternalSharingModel&&field.relationshipOrder==null){
            const parent=await run(['sobject','describe','--sobject','HR_Employee__c',...target],'Borrado restringido');
            const reverse=parent?.childRelationships?.find(link=>link.childSObject===object&&link.field==='HR_Employee__c');
            if(reverse?.restrictedDelete===true&&reverse.cascadeDelete===false)return row.InternalSharingModel==='Private'?'private':'converted';
            fail(`Lookup sin restriccion acreditada (relacion=${Boolean(reverse)}, restrict=${reverse?.restrictedDelete===true}, cascada=${reverse?.cascadeDelete===true}).`);
        }
        if(row.InternalSharingModel==='ControlledByParent'&&row.ExternalSharingModel==='ControlledByParent'&&field.relationshipOrder===0)return 'detail';
        fail(`Modelo inesperado (interno=${row.InternalSharingModel}, externo=${row.ExternalSharingModel}, orden=${field.relationshipOrder??'ninguno'}).`);
    }
    let current=await state();
    if(process.argv[2]==='--status'){
        const definition=(await query("SELECT SharingModel FROM CustomObject WHERE DeveloperName='HR_Employee_Policy_Ack' AND NamespacePrefix=null LIMIT 1",['--use-tooling-api']))[0];
        const shares=await query("SELECT QualifiedApiName FROM EntityDefinition WHERE QualifiedApiName='HR_Employee_Policy_Ack__Share' LIMIT 1");
        console.log(`Catalogo=${current}; Tooling=${definition?.SharingModel}; tabla de shares=${shares.length===1}.`);
        if(current!=='private'||!['None','Private'].includes(definition?.SharingModel)||shares.length!==1)fail('Privacidad no acreditada; inspeccion sin escrituras.');return;
    }
    if(current==='private'){console.log('Lookup privado ya verificado; sin despliegue.');return;}
    const work=fs.mkdtempSync(path.join(os.tmpdir(),'hr-ack-schema-'));
    try{
        for(const step of (current==='detail'?['lookup','sharing']:['sharing'])){
            if((await query(`SELECT Id FROM ${object} LIMIT 1`,['--all-rows'])).length)fail('Hay acuses operativos: no se cambia propiedad ni se descartan filas.');
            if((await query(`SELECT Id FROM ObjectPermissions WHERE SObjectType='${object}' AND Parent.IsOwnedByProfile=false AND (PermissionsRead=true OR PermissionsCreate=true) LIMIT 1`)).length)fail('Ya hay concesiones operativas: conversion bloqueada.');
            const stage=path.join(work,step);execFileSync(process.env.PYTHON||'python',['-B','scripts/metadata/ack_private_schema.py',stage,step],{stdio:['ignore','pipe','pipe']});
            const deployed=await run(['project','deploy','start','--metadata-dir',stage,'--test-level','RunSpecifiedTests','--tests','HR_Disciplinary_Action_Test','--wait','60',...target],'Esquema '+step);
            if(deployed?.status!=='Succeeded'||deployed.success!==true||deployed.done!==true||deployed.numberComponentErrors!==0||deployed.details?.runTestResult?.numFailures!==0||!(deployed.details.runTestResult.numTestsRun>0))fail('Conversion sin evidencia suficiente.');
            current=await state();if(current==='private')break;if(current!=='converted')fail('El lookup no se ha convertido.');
        }
        if(current!=='private')fail('No se acredito el lookup privado.');console.log('Lookup privado verificado. Sin permisos, datos ni cambios en el archivo historico.');
    }finally{fs.rmSync(work,{recursive:true,force:true});}
}
prepare().catch(error=>{console.error(error.message);process.exitCode=1;});