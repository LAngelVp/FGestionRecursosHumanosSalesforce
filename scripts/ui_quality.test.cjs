const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const root = path.resolve(__dirname,'..');
const base = path.join(root,'force-app/main/default');
const ui = path.join(base,'lwc');
const labelXML = fs.readFileSync(path.join(base,'labels/CustomLabels.labels-meta.xml'),'utf8');
const read = (bundle,file=bundle+'.js') => fs.readFileSync(path.join(ui,bundle,file),'utf8');
const names = text => text.split(' ').map(key => 'HR_'+key+'__c');

function load(bundle,file= bundle+'.js',bindings={}) {
    const exports = [];
    let source = read(bundle,file).replace(/^import (.+?) from ['"]([^'"]+)['"];?\s*$/gm,(_,items,id)=>{
        if(items.startsWith('{')){for(const entry of items.slice(1,-1).split(',')){const [name,alias]=entry.trim().split(/\s+as\s+/);bindings[alias||name]??=()=>{};}}
        else if(id.startsWith('@salesforce/label/')){const key=id.split('c.').at(-1);assert.ok(labelXML.includes('<fullName>'+key+'</fullName>'),key);bindings[items]??=key+' {0} {1}';}
        else bindings[items]??=()=>{};
        return '';
    }).replace(/@wire\([^\n]*?\)\s*/g,'').replace(/@api\s+/g,'');
    if(source.includes('export default class'))source=source.replace('export default class','return class');
    else {source=source.replace(/export (const|function) (\w+)/g,(_,kind,name)=>{exports.push(name);return kind+' '+name;});source+='\nreturn {'+exports.join(',')+'};';}
    return vm.compileFunction(source,Object.keys(bindings),{filename:file})(...Object.values(bindings));
}
const domain=load('hrEnterpriseUi','hrValidationRules.js');
const wizard=load('hrEnterpriseDialog','wizard.js');
class ModalBase {close(result){this.result=result;}}
function modal(props={}){const Klass=load('hrEnterpriseDialog',undefined,{LightningModal:ModalBase,...wizard});const view=Object.assign(new Klass(),{validation:domain.validation,info:{},record:{},...props});view.connectedCallback();return view;}
function control(name,value,props={}){return {name,value,dataset:{},reported:0,focused:0,setCustomValidity(message){this.message=message;},reportValidity(){this.reported++;return !this.message;},focus(){this.focused++;},...props};}

test('all bundles: structurally balanced templates, footer-only actions, typed bindings and SLDS spacing',()=>{
    const result=execFileSync(process.env.PYTHON||'python',['-B','scripts/metadata/ui_audit.py'],{cwd:root,encoding:'utf8'});assert.match(result,/spacing OK/);
    const html=read('hrEnterpriseDialog','hrEnterpriseDialog.html');assert.match(html,/<lightning-progress-indicator[^>]*current-step=\{currentStep\}/);assert.match(html,/<lightning-modal-footer>[\s\S]*onclick=\{advance\}[\s\S]*onclick=\{confirm\}/);
    for(const dir of fs.readdirSync(ui,{withFileTypes:true}).filter(item=>item.isDirectory())){for(const name of fs.readdirSync(path.join(ui,dir.name)).filter(n=>n.endsWith('.html'))){const html=read(dir.name,name);for(const match of html.matchAll(/lwc:spread=\{controls\.(\w+)\}/g)){assert.ok(domain.controlProps[match[1]],dir.name+': '+match[1]);assert.match(read(dir.name),/controls\s*=\s*controlProps|get controls\(\)\{return \{\.\.\.controlProps/);}assert.doesNotMatch(html,/<(?:script|link|style)\b/i);}}
});

test('patterns work with HTML v semantics and preserve string identifiers',()=>{
    for(const [key,good,bad] of [ ['person',"Ángela O'Neil",'R2'],['code','MX-A_2','A B'],['email','a@b.mx','a@b'],['phone','+52 5512345678','abcdef1234'],['rfc','abc0101011x2','ABC010101!!2'],['curp','ABCD010101HDFBCD09','a123'],['nss','01234567890','123'],['postal','01234','0123'],['bank','001234567890123456','123A'],['pin','0004','12 34'],['url','https://example.invalid/x','http://?'],['token','f'.repeat(64),'12345678'] ]){
        const rule=domain.rules[key];assert.equal(domain.issue(good,rule),'',key);assert.ok(domain.issue(bad,rule),key);assert.ok(new RegExp(rule.pattern,'v').test(domain.normalize(good,rule)),key);}
    assert.ok(domain.issue('1'.repeat(9),domain.rules.pin));assert.equal(domain.normalize('00001234567',domain.rules.nss),'00001234567');assert.equal(domain.normalize('abc0101011x2',domain.rules.rfc),'ABC0101011X2');
});

test('schema-derived types, FLS, lengths and numeric precision',()=>{
    for(const [obj,field] of [['Service_Request','Details'],['Service_Request','Resolution_Notes'],['Service_Request','Proposed_Value'],['Disciplinary_Action','Description'],['Disciplinary_Action','Resolution'],['Candidate','Notes'],['Employee','Address'],['Training_Course','Objectives'],['Contract','Notes']]){
        const name=names(field)[0],xml=fs.readFileSync(path.join(base,'objects','HR_'+obj+'__c','fields',name+'.field-meta.xml'),'utf8'),max=Number(xml.match(/<length>(\d+)<\/length>/)[1]);
        const fields=domain.describeInputs([name,'secret'],{[name]:{dataType:'TextArea',length:max,createable:true},secret:{createable:false}},{},[name]);assert.equal(fields.length,1);assert.equal(fields[0].props.maxLength,max);assert.equal(fields[0].props.minLength,10);
    }
    const amount=domain.fieldRule('HR_Current_Salary__c',{dataType:'Currency',precision:16,scale:2});assert.equal(amount.formatter,'currency');assert.ok(domain.issue(-1,amount));assert.ok(domain.issue('1.001',amount));assert.equal(domain.issue('0.00',amount),'');
    for(const [key,good,bad] of [['latitude',-90,-91],['longitude',180,181],['score',100,100.01]]){assert.equal(domain.issue(good,domain.rules[key]),'');assert.ok(domain.issue(bad,domain.rules[key]));}
    assert.ok(domain.issue(0,domain.fieldRule('HR_Max_Capacity__c',{dataType:'Int',precision:4})));assert.equal(domain.validFile({size:1,name:'cv.txt'},2,['.pdf']),false);
});

test('date, coordinate and compensation relationships reject invalid boundaries',()=>{
    for(const [low,high] of [['Start_Date','End_Date'],['Period_Start','Period_End'],['End_Date','Payment_Date'],['Hire_Date','Termination_Date']]){const [start,end]=names(low+' '+high);assert.ok(domain.recordErrors({[start]:'2026-03-01',[end]:'2026-02-28'})[end]);assert.deepEqual(domain.recordErrors({[start]:'2026-03-01',[end]:'2026-03-01'}),{});}
    assert.ok(domain.recordErrors({HR_Birth_Date__c:'2026-12-22'},'2026-12-22').HR_Birth_Date__c);assert.ok(domain.issue('2025-02-29',{type:'date'}));assert.equal(domain.issue('2024-02-29',{type:'date'}),'');assert.ok(domain.recordErrors({HR_Geo_Location__Latitude__s:0}).HR_Geo_Location__Longitude__s);assert.deepEqual(domain.recordErrors({HR_Start_Time__c:'22:00',HR_End_Time__c:'06:00'}),{});assert.ok(domain.recordErrors({HR_Min_Salary__c:20,HR_Max_Salary__c:10}).HR_Max_Salary__c);
});

test('report every visible control, skip disabled/hidden, focus first; clear errors on correction',()=>{
    const first=control('email','invalid',{dataset:{rule:'email'}}),second=control('note','short',{dataset:{rule:'reason'}}),hidden=control('hidden','',{required:true,closest:()=>({})}),off=control('off','',{required:true,disabled:true});const template={querySelectorAll:()=>[first,second,hidden,off]};assert.equal(domain.validateContainer(template),false);assert.deepEqual([first.reported,second.reported,hidden.reported,off.reported],[1,1,0,0]);assert.deepEqual([first.focused,second.focused],[1,0]);first.value='a@b.mx';second.value='Motivo de prueba';assert.ok(domain.validateContainer(template));assert.equal(first.message,'');
});

test('each field belongs to exactly one step; single-step forms stay simple',()=>{
    for(const name of ['Employee','Contract','Position','Department','Performance_Review','Training_Course','Disciplinary_Action','Recurring_Deduction']){const object='HR_'+name+'__c',fields=wizard.defaultFields(object),steps=wizard.stepsFor(object,fields);assert.ok(steps.length>=2,name);assert.deepEqual(steps.flatMap(s=>s.fields).sort(),[...fields].sort());assert.equal(new Set(steps.map(s=>s.value)).size,steps.length);}
    assert.equal(wizard.stepsFor('',[],false).length,1);assert.equal(wizard.stepsFor('',[],true).length,2);
});

test('delegated confirmation blocks invalid PIN, clears it and invokes command once',async()=>{
    const view=modal({confirmPin:true,prompt:'PIN',promptType:'password'}),input=control('answer','bad',{required:true});let calls=0;
    view.template={querySelectorAll:selector=>selector==='[data-field]'?[]:view.stepIndex?[input]:[],querySelector:()=>null};view.command=async(_,pin)=>{calls++;assert.equal(pin,'058194');return 'ack';};
    view.advance();assert.equal(view.stepIndex,1);view.answer='bad';view.confirm();assert.equal(calls,0);assert.equal(input.focused,1);view.previous();assert.equal(view.answer,'');view.advance();view.answer=input.value='058194';view.confirm();view.confirm();await new Promise(resolve=>setImmediate(resolve));assert.equal(calls,1);assert.equal(view.answer,'');assert.deepEqual(view.result,{saved:true,id:'ack'});
});

test('LDS edit preserves earlier steps, omits unchanged/immutable fields and normalizes payload',()=>{
    const object='HR_Employee__c',fields=names('First_Name Last_Name Email Phone Department Hire_Date Current_Salary Tax_ID');const metadata=Object.fromEntries(fields.map(name=>[name,{dataType:'String',length:80,updateable:true}]));metadata.HR_Current_Salary__c={dataType:'Currency',precision:16,scale:2,updateable:true};metadata.HR_Department__c={dataType:'Reference',updateable:false};
    const view=modal({objectName:object,recordId:'employee',fields,info:{data:{fields:metadata}},record:{data:{fields:{}}},ready:true});let submitted,calls=0;
    const inputs=view.formFields.map(field=>control(field.name,'',{dataset:{field:field.name},closest:()=>view.steps[view.stepIndex].fields.includes(field.name)?null:{}}));const first=inputs.find(el=>el.name==='HR_First_Name__c'),rfc=inputs.find(el=>el.name==='HR_Tax_ID__c');view.template={querySelectorAll:()=>inputs,querySelector:selector=>selector==='lightning-record-edit-form'?{submit(values){submitted=values;calls++;}}:null};
    first.value='X1';view.advance();assert.equal(view.stepIndex,0);first.value='María';view.changed({target:first});view.advance();view.previous();assert.equal(view.baseValues.HR_First_Name__c,'María');view.advance();view.advance();rfc.value='abc0101011x2';view.changed({target:rfc});view.confirm();view.confirm();assert.equal(calls,1);assert.deepEqual(submitted,{HR_First_Name__c:'María',HR_Tax_ID__c:'ABC0101011X2'});assert.equal(view.names.includes('HR_Department__c'),false);
});

test('vacation table rejects overlaps and fractions before Apex and sends valid numbers',async()=>{
    let calls=0;const Klass=load('hrVacationRules',undefined,{LightningElement:class{},core:{ERR_BAND:'band'},fieldNames:names,...domain,saveRules:async({changes})=>{calls++;assert.equal(typeof changes[0].HR_Max_Years__c,'number');},refreshApex:async()=>{}});const view=new Klass();view.info={data:{fields:Object.fromEntries(view.fields.map(name=>[name,{dataType:'Int',precision:3,scale:0}]))}};view.template={querySelectorAll:()=>[],querySelector:()=>null};view.list={data:[{Id:'one',HR_Min_Years__c:1,HR_Max_Years__c:2,HR_Entitled_Days__c:12,HR_Is_Active__c:true},{Id:'two',HR_Min_Years__c:3,HR_Max_Years__c:4,HR_Entitled_Days__c:16,HR_Is_Active__c:true}]};const save=max=>view.save({detail:{draftValues:[{Id:'one',HR_Max_Years__c:max}]}});
    await save(3);assert.equal(calls,0);assert.ok(view.tableErrors.rows.one);await save(1.5);assert.equal(calls,0);await save('2');assert.equal(calls,1);
});

test('additional approver accepts exactly one identity, and rejection needs a real reason',async()=>{
    let sends=0;const Klass=load('hrContractApprovals',undefined,{LightningElement:class{},labels:{},...domain,submit:async()=>sends++,decide:async()=>sends++,refreshApex:async()=>{},notifyRecordUpdateAvailable:async()=>{},ShowToastEvent:class{}});
    for(const [userId,email,expected] of [[null,'',0],['user','a@b.mx',0],['user','',1],[null,'a@b.mx',1]]){
        const view=new Klass();view.extra=[{key:'one',userId,email}];const user=control('userId',userId,{dataset:{key:'one'}}),mail=control('email',email,{dataset:{key:'one',rule:'email'}});view.template={querySelectorAll:()=>[user,mail]};view.dispatchEvent=()=>{};const before=sends;await view.command({currentTarget:{name:'submit'}});assert.equal(sends-before,expected);
    }
    const view=new Klass();view.template={querySelectorAll:()=>[control('note','Corto',{dataset:{rule:'note'}})]};const before=sends;await view.command({currentTarget:{name:'reject'}});assert.equal(sends,before);
    view.template={querySelectorAll:()=>[control('note','a'.repeat(1001),{dataset:{rule:'note'}})]};await view.command({currentTarget:{name:'submit'}});assert.equal(sends,before);assert.ok(domain.issue(0,domain.rules.salary));
});