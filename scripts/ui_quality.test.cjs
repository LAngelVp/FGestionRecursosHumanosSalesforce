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
    for(const [key,good,bad] of [ ['person',"Ángela O'Neil",'R2'],['code','MX-A_2','A B'],['email','a@b.mx','a@b'],['phone','+52 5512345678','abcdef1234'],['rfc','abc0101011x2','ABC010101!!2'],['curp','ABCD010101HDFBCD09','a123'],['nss','01234567890','123'],['postal','01234','0123'],['bank','001234567890123456','123A'],['pin','000042','12 3456'],['url','https://example.invalid/x','http://?'],['token','f'.repeat(64),'12345678'] ]){
        const rule=domain.rules[key];assert.equal(domain.issue(good,rule),'',key);assert.ok(domain.issue(bad,rule),key);assert.ok(new RegExp(rule.pattern,'v').test(domain.normalize(good,rule)),key);}
    assert.ok(domain.issue('1'.repeat(9),domain.rules.pin));assert.equal(domain.normalize('00001234567',domain.rules.nss),'00001234567');assert.equal(domain.normalize('abc0101011x2',domain.rules.rfc),'ABC0101011X2');
});

test('kiosk and delegated modal accept precisely six to eight decimal digits',()=>{
    const kiosk=load('hrAttendanceKiosk','pinInput.js',{rules:domain.rules});
    const dialog=modal({confirmPin:true,prompt:'PIN',promptType:'password'});
    assert.equal(kiosk.pinInputLimit,8);
    for(const rule of [domain.rules.pin,dialog.promptRule]){
        for(const size of [5,6,7,8,9])assert.equal(!domain.issue('0'.repeat(size),rule),size>=6&&size<=8);
        for(const value of ['12 3456','ABCDEF','123456\n'])assert.ok(domain.issue(value,rule));
    }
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

test('active country selects fiscal rules for both input properties and submission',()=>{
    for(const value of ['Li',"O'Connor",'Jean-Luc','Nguyễn','李明'])assert.equal(domain.issue(value,domain.rules.person),'');
    for(const name of names('Tax_ID Company_Tax_ID CURP NSS Postal_Code')){
        const metadata={[name]:{dataType:'String',length:24,createable:true}},input=control(name,'K1A 0B1',{dataset:{field:name}});
        for(const [country,accepted] of [['mx',false],['CA',true]]){
            const field=domain.describeInputs([name],metadata,{},[],false,country)[0];
            assert.equal(new RegExp(field.props.pattern,'v').test(input.value),accepted);
            assert.equal(domain.validateContainer({querySelectorAll:()=>[input]},{metadata,country}),accepted);
        }
        for(const value of ['a'.repeat(25),'AB<>CD'])assert.ok(domain.issue(value,domain.fieldRule(name,metadata[name],{country:'CA'})));
    }
});

test('date, coordinate and compensation relationships reject invalid boundaries',()=>{
    for(const [low,high] of [['Start_Date','End_Date'],['Period_Start','Period_End'],['End_Date','Payment_Date'],['Hire_Date','Termination_Date']]){const [start,end]=names(low+' '+high);assert.ok(domain.recordErrors({[start]:'2026-03-01',[end]:'2026-02-28'})[end]);assert.deepEqual(domain.recordErrors({[start]:'2026-03-01',[end]:'2026-03-01'}),{});}
    assert.ok(domain.recordErrors({HR_Birth_Date__c:'2026-12-22'},'2026-12-22').HR_Birth_Date__c);assert.ok(domain.issue('2025-02-29',{type:'date'}));assert.equal(domain.issue('2024-02-29',{type:'date'}),'');assert.ok(domain.recordErrors({HR_Geo_Location__Latitude__s:0}).HR_Geo_Location__Longitude__s);assert.deepEqual(domain.recordErrors({HR_Start_Time__c:'22:00',HR_End_Time__c:'06:00'}),{});assert.ok(domain.recordErrors({HR_Min_Salary__c:20,HR_Max_Salary__c:10}).HR_Max_Salary__c);
});

test('branding distinguishes verified, default and an unavailable email diagnosis',()=>{
    const Settings=load('hrAdminSettings',undefined,{LightningElement:class{},core:{},common:{},verifiedSender:'verified',defaultSender:'default',invalid:'unavailable'});
    const view=new Settings();
    for(const [status,label,error] of [[{},'',''],[{data:true},'verified',''],[{data:false},'default',''],[{error:true},'','unavailable']]){
        view.senderStatus=status;assert.equal(view.senderLabel,label);assert.equal(view.senderError,error);
    }
});

test('policy receipt is scoped to the current selection and late replies never restore an old receipt',async()=>{
    const pending=[],Policy=load('hrPolicyCenter',undefined,{LightningElement:class{},NavigationMixin:base=>base,core:{ERR_ACCESS:'denied'},acknowledgements:args=>new Promise((resolve,reject)=>pending.push({args,resolve,reject}))});
    const view=new Policy();view.selected='policy';await view.readReceipts();assert.equal(pending.length,0);view.self={data:{Id:'self'}};view.employeeId='first';
    const first=view.readReceipts();view.employeeId='second';const second=view.readReceipts();assert.equal(view.disabled,true);
    assert.deepEqual(pending.map(call=>call.args.employeeId),['first','second']);pending[1].resolve([{HR_Employee__c:'second'}]);await second;
    pending[0].resolve([{HR_Employee__c:'first'}]);await first;assert.equal(view.receipt.HR_Employee__c,'second');assert.equal(view.disabled,true);
    const denied=view.readReceipts();pending[2].reject(Error());await denied;assert.equal(view.receipt,undefined);assert.equal(view.readError,'denied');assert.equal(view.disabled,true);
});

const importLimits={rows:10000,batch:100,bytes:4000000,pageBytes:150000,preview:50,columns:1024,headerLength:255,sampleLength:48};
const importField=(apiName,label,aliases=[],props={})=>({apiName,label,aliases,semantic:apiName.replace(/^HR_/,'').replace(/__c$/,''),dataType:'STRING',maxLength:80,required:true,...props});
const branchFields=[importField('HR_Code__c','Código de sucursal',['code','codigo'],{externalKey:true}),importField('Name','Nombre',['name']),importField('HR_Country__c','País',['country']),importField('HR_City__c','Ciudad',['city'],{required:false})];
const loadCsv=()=>load('hrBulkImporter','csv.js',{...domain});
test('packaged SheetJS reads CSV text faithfully; hierarchy planning and formula-safe results',()=>{
    const resource=path.join(base,'staticresources','SheetJS.resource'),source=execFileSync(process.env.PYTHON||'python',['-B','-c','import sys,zipfile;sys.stdout.buffer.write(zipfile.ZipFile(sys.argv[1]).read("xlsx.full.min.js"))',resource],{maxBuffer:3000000,encoding:'utf8'});
    const globals={};vm.runInNewContext(source,globals);const engine=globals.XLSX,csv=loadCsv();
    const {headers,entries}=csv.readCsv(engine,'\ufeffcode,name,country\r\n0002,"Centre, \"\"Nord\"\"\nParis",FR',importLimits,'csv');assert.deepEqual([...headers],['code','name','country']);
    assert.equal(entries[0].values.code,'0002');assert.equal(entries[0].values.name,'Centre, "Nord"\nParis');assert.throws(()=>csv.readCsv(engine,'Código,codigo\nAA,MX',importLimits,'csv'));
    const external=csv.readCsv(engine,'folio;nomina;Extra\r\n0001;Ana;otro',importLimits,'csv');assert.equal(external.entries[0].values.folio,'0001');
    const employee=(code,manager,line)=>({line,values:{code,manager,first:'Li',last:'Jean-Luc',email:code+'@example.invalid',tax:'CA-'+code,hired:'2025-03-01',branch:'BR',department:'DP',position:'PO'}});
    const staff=[employee('CH','BOSS',2),employee('BOSS','',3),employee('XX','YY',4),employee('YY','XX',5),employee('CH','',6)];
    const fields=[importField('HR_Employee_Code__c','Código',['code'],{externalKey:true}),importField('HR_Manager__c','Jefe',['manager'],{required:false,referenceMode:'code'}),importField('HR_Email__c','Correo',['email'],{dataType:'EMAIL'}),importField('HR_Tax_ID__c','Fiscal',['tax'])];
    const mapping=csv.autoMap(Object.keys(staff[0].values),fields);const batches=csv.planRows(staff,fields,mapping,'HR_Manager__c',{parent:'parent',duplicate:'duplicate',invalid:'invalid'},{...importLimits,batch:2});
    assert.deepEqual(batches.slice(0,2).map(batch=>batch[0].code),['BOSS','CH']);assert.deepEqual(staff.slice(2).map(row=>row.invalid),['parent','parent','duplicate']);
    assert.match(csv.csvOutput([['code','result'],['=1+1','invalid']]),/'=1\+1/);
});

function bulkImporter(bindings){
    const Importer=load('hrBulkImporter',undefined,{LightningElement:class{},admin:true,core:{ERR_DATA:'invalid'},...domain,...loadCsv(),...bindings});
    return ()=>Object.assign(new Importer(),{config:{data:{entityKey:'branch',fields:branchFields,hierarchyField:null,limits:importLimits}}});
}

test('template and results download on the first click without SheetJS',async()=>{
    const blobs=[],downloads=[],cleanup=[],revoked=[];let loads=0,globalReads=0;
    const make=bulkImporter({window:{get XLSX(){globalReads++;}},loadScript:()=>{loads++;return Promise.resolve();},line:'Fila',code:'Código',result:'Resultado',
        URL:{createObjectURL(blob){blobs.push(blob);return 'blob:test-'+blobs.length;},revokeObjectURL(url){revoked.push(url);}},setTimeout:callback=>cleanup.push(callback)});
    const view=make(),link={click(){downloads.push([this.download,this.href]);}};view.template={querySelector:selector=>selector==='[data-download]'?link:null};
    view.rows=[{line:2,code:'private-source-value',status:'Revisar "código",\r\nsegunda línea'}];
    view.exportFile({currentTarget:{name:'template'}});view.changeMode({detail:{value:'required'}});
    for(const name of ['template','results']){const event={currentTarget:{name}};view.exportFile(event);event.currentTarget=null;}
    assert.deepEqual(downloads,[['branch.csv','blob:test-1'],['branch.csv','blob:test-2'],['branch-result.csv','blob:test-3']]);
    assert.equal(loads,0);assert.equal(globalReads,0);assert.equal(view.error,'');
    const content=await Promise.all(blobs.map(async blob=>Buffer.from(await blob.arrayBuffer()).toString('utf8')));
    assert.deepEqual(content,['\uFEFFCódigo de sucursal,Nombre,País,Ciudad','\uFEFFCódigo de sucursal,Nombre,País','\uFEFFFila,Resultado\r\n2,"Revisar ""código"",\r\nsegunda línea"']);
    cleanup.forEach(callback=>callback());assert.deepEqual(revoked,['blob:test-1','blob:test-2','blob:test-3']);
});

test('CSV uploads wait for one shared SheetJS load before reading the file',async()=>{
    let finish,engine,loads=0,globalReads=0,fileReads=0,previews=0;
    const pending=new Promise(resolve=>{finish=resolve;});
    const make=bulkImporter({window:{get XLSX(){globalReads++;return engine;}},loadScript:()=>{loads++;return pending;},validateContainer:()=>true,
        preview:async({payload})=>{previews++;assert.equal(JSON.parse(payload)[0].code,'0002');return [{ok:true}];}});
    const file={name:'branches.csv',size:32,async text(){fileReads++;return 'code,name,country\r\n0002,Li,CA';}},event={currentTarget:{files:[file]}};
    const first=make(),second=make(),uploads=[first.choose(event),second.choose(event)];
    assert.equal(fileReads,0);assert.equal(globalReads,0);assert.equal(previews,0);
    engine={read:()=>({SheetNames:['csv'],Sheets:{csv:{}}}),utils:{sheet_to_json:()=>[['code','name','country'],['0002','Li','CA']]}};
    finish();await Promise.all(uploads);assert.equal(loads,1);assert.equal(fileReads,2);assert.equal(previews,0);
    await Promise.all([first.prevalidate(),second.prevalidate()]);assert.equal(previews,2);
    for(const view of [first,second]){assert.equal(view.error,'');assert.equal(view.rows[0].code,'0002');}
});

test('a failed or incomplete SheetJS load does not poison later uploads',async()=>{
    const browser={};let loads=0,fileReads=0;
    const make=bulkImporter({window:browser,validateContainer:()=>true,loadScript:async()=>{if(++loads===1)throw Error('load');},preview:async()=>[{ok:true}]});
    const view=make(),event={currentTarget:{files:[{name:'branches.csv',size:32,async text(){fileReads++;return 'code,name,country\r\n0002,Li,CA';}}]}};
    await view.choose(event);assert.equal(view.error,'invalid');assert.equal(view.busy,false);assert.equal(fileReads,0);
    await view.choose(event);assert.equal(view.error,'invalid');assert.equal(view.busy,false);assert.equal(fileReads,0);
    browser.XLSX={read:()=>({SheetNames:['csv'],Sheets:{csv:{}}}),utils:{sheet_to_json:()=>[['code','name','country'],['0002','Li','CA']]}};
    await view.choose(event);assert.equal(view.error,'');assert.equal(view.entries[0].values.code,'0002');assert.equal(view.rows.length,0);
    await view.prevalidate();assert.equal(view.rows[0].code,'0002');assert.equal(fileReads,1);assert.equal(loads,3);
});

test('report every visible control, skip disabled/hidden, focus first; clear errors on correction',()=>{
    const first=control('email','invalid',{dataset:{rule:'email'}}),second=control('note','short',{dataset:{rule:'reason'}}),hidden=control('hidden','',{required:true,closest:()=>({})}),off=control('off','',{required:true,disabled:true});const template={querySelectorAll:()=>[first,second,hidden,off]};assert.equal(domain.validateContainer(template),false);assert.deepEqual([first.reported,second.reported,hidden.reported,off.reported],[1,1,0,0]);assert.deepEqual([first.focused,second.focused],[1,0]);first.value='a@b.mx';second.value='Motivo de prueba';assert.ok(domain.validateContainer(template));assert.equal(first.message,'');
});

test('each field belongs to exactly one step; single-step forms stay simple',()=>{
    for(const name of ['Employee','Contract','Position','Department','Performance_Review','Training_Course','Disciplinary_Action','Recurring_Deduction']){const object='HR_'+name+'__c',fields=wizard.defaultFields(object),steps=wizard.stepsFor(object,fields);assert.ok(steps.length>=2,name);assert.deepEqual(steps.flatMap(s=>s.fields).sort(),[...fields].sort());assert.equal(new Set(steps.map(s=>s.value)).size,steps.length);}
    assert.equal(wizard.stepsFor('',[],false).length,1);assert.equal(wizard.stepsFor('',[],true).length,2);
});

test('modal and training roster leave Tab to Lightning and restore focus on Escape',()=>{
    const view=modal({prompt:'PIN',promptType:'password'});let closed=0;view.close=()=>closed++;view.answer='012345';
    const key=(value,shiftKey=false)=>({key:value,shiftKey,preventDefault(){this.defaultPrevented=true;},stopPropagation(){this.stopped=true;}});
    for(const shift of [false,true]){const tab=key('Tab',shift);view.keydown(tab);assert.equal(tab.defaultPrevented,undefined);}view.keydown({...key('Escape'),defaultPrevented:true});assert.equal(closed,0);
    view.keydown(key('Escape'));assert.equal(closed,1);assert.equal(view.answer,'');
    const Catalog=load('hrTrainingCatalog',undefined,{LightningElement:class{},labels:{},col:()=>({}),rowActions:()=>({}),targetLabel:'{0}: {1}'}),catalog=new Catalog();let headingFocus=0,openerFocus=0;
    const opener={dataset:{id:'course'},isConnected:true,focus(){openerFocus++;}};catalog.template={querySelector:()=>({focus(){headingFocus++;}})};
    catalog.selectCourse({currentTarget:opener});catalog.renderedCallback();catalog.renderedCallback();assert.equal(headingFocus,1);assert.equal(catalog.context('Inscribir','Curso $&'),'Inscribir: Curso $&');
    const tab=key('Tab');catalog.rosterKey(tab);assert.equal(tab.defaultPrevented,undefined);catalog.rosterKey(key('Escape'));assert.equal(catalog.courseId,undefined);assert.equal(openerFocus,1);
    for(const bundle of ['hrTrainingCatalog','hrEnterpriseDialog']){const html=read(bundle,bundle+'.html');assert.match(html,/aria-live="polite"/);assert.doesNotMatch(html,/tabindex="[1-9]/);assert.match(html,/aria-label=/);}
});

test('hero pill and muted heading text meet AA contrast against their actual backgrounds',()=>{
    const css=read('hrDesignSystem','hrDesignSystem.css'),block=css.match(/\.hr-hero lightning-badge,[^{]+\{([^}]+)\}/)[1];
    const color=(source,property)=>source.match(new RegExp(property+':\\s*(#[0-9a-f]{6})','i'))[1];
    const lum=hex=>hex.slice(1).match(/../g).map(pair=>parseInt(pair,16)/255).map(value=>value<=0.04045?value/12.92:((value+0.055)/1.055)**2.4).reduce((sum,value,index)=>sum+value*[0.2126,0.7152,0.0722][index],0);
    const contrast=(first,last)=>(Math.max(lum(first),lum(last))+0.05)/(Math.min(lum(first),lum(last))+0.05);
    assert.ok(contrast(color(block,'--slds-c-badge-text-color'),color(block,'--slds-c-badge-color-background'))>=4.5);
    const stops=css.match(/--hr-accent:[^;]+/)[0].match(/#[a-f0-9]{6}/gi),caption=color(css.match(/\.hr-hero-label\s*\{[^}]+/)[0],'color');for(const stop of stops)assert.ok(contrast(caption,stop)>=4.5);
});

test('delegated confirmation blocks invalid PIN, clears it and invokes command once',async()=>{
    const view=modal({confirmPin:true,prompt:'PIN',promptType:'password'}),input=control('answer','bad',{required:true});let calls=0;
    view.template={querySelectorAll:selector=>selector==='[data-field]'?[]:view.stepIndex?[input]:[],querySelector:()=>null};view.command=async(_,pin)=>{calls++;assert.equal(pin,'058194');return 'ack';};
    view.advance();assert.equal(view.stepIndex,1);view.answer='bad';view.confirm();assert.equal(calls,0);assert.equal(input.focused,1);view.previous();assert.equal(view.answer,'');view.advance();view.answer=input.value='058194';view.confirm();view.confirm();await new Promise(resolve=>setImmediate(resolve));assert.equal(calls,1);assert.equal(view.answer,'');assert.deepEqual(view.result,{saved:true,id:'ack'});
});

test('LDS edit preserves earlier steps, omits unchanged/immutable fields and normalizes payload',()=>{
    const object='HR_Employee__c',fields=names('First_Name Last_Name Email Phone Department Hire_Date Current_Salary Tax_ID');const metadata=Object.fromEntries(fields.map(name=>[name,{dataType:'String',length:80,updateable:true}]));metadata.HR_Current_Salary__c={dataType:'Currency',precision:16,scale:2,updateable:true};metadata.HR_Department__c={dataType:'Reference',updateable:false};
    const view=modal({objectName:object,recordId:'employee',fields,info:{data:{fields:metadata}},record:{data:{fields:{}}},countryContext:{data:'MX'},ready:true});let submitted,calls=0;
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

test('visual mapping resolves API names, Spanish labels and aliases, and flags missing or duplicate destinations',()=>{
    const csv=loadCsv(),fields=[...branchFields,importField('HR_Street__c','Calle',['via'],{required:false}),importField('Other__c','Otra calle',['via'],{required:false})];
    const mapping=csv.autoMap(['CÓDIGO','nombre','pais','HR_City__c','via','desconocido'],fields);assert.equal(mapping['CÓDIGO'],'HR_Code__c');assert.equal(mapping.pais,'HR_Country__c');assert.equal(mapping.HR_City__c,'HR_City__c');assert.equal(mapping.via,'');assert.equal(mapping.desconocido,'');
    let state=csv.mappingState(fields,mapping);assert.equal(state.missing.length,0);assert.equal(state.duplicate,false);mapping.pais='Name';state=csv.mappingState(fields,mapping);assert.equal(state.missing[0].apiName,'HR_Country__c');assert.equal(state.duplicate,true);
    mapping.desconocido='HR_Street__c';assert.deepEqual(csv.sentValues({values:{desconocido:'Calle Uno',via:'secreto ignorado'}},mapping),{desconocido:'Calle Uno'});
});

test('mapping screen gates Apex, masks samples and exports only row numbers and outcomes',async()=>{
    const calls=[],writes=[],progress=[],blobs=[];
    const fields=[importField('HR_Employee_Code__c','Código',['clave'],{externalKey:true}),importField('HR_First_Name__c','Nombre',['first']),
        importField('HR_Current_Salary__c','Sueldo',['salario'],{required:false,sensitive:true,dataType:'CURRENCY',precision:16,scale:2})];
    const engine={read:()=>({SheetNames:['csv'],Sheets:{csv:{}}}),utils:{sheet_to_json:()=>[['Clave','Nombres NOI','SALARIO','Extra'],['AA01','Li','4362.71','no-exportar'],['AA02','','7354.26','no-exportar']]}};
    const make=bulkImporter({window:{XLSX:engine},loadScript:async()=>{},validateContainer:()=>true,hidden:'oculto',processed:'Procesada',
        preview:async args=>{calls.push(args);return [{ok:Boolean(JSON.parse(args.payload)[0].Clave)}];},begin:async args=>{assert.deepEqual(args,{kind:'employee',total:2});return 'run';},
        applyBatch:async args=>{writes.push(args);progress.push(view.percent);return [{ok:Boolean(JSON.parse(args.payload)[0].Clave)}];},
        URL:{createObjectURL(blob){blobs.push(blob);return 'blob:test';},revokeObjectURL(){}},setTimeout:callback=>callback()});
    const view=make();view.template={querySelector:()=>({click(){}})};view.select({currentTarget:{value:'employee'}});assert.equal(view.schema,null);
    view.config={data:{entityKey:'employee',fields,hierarchyField:null,limits:{...importLimits,batch:1}}};
    await view.choose({currentTarget:{files:[{size:99,name:'personal.csv',text:async()=>'personal'}]}});assert.equal(calls.length,0);
    const set=(header,target)=>view.assign({currentTarget:{dataset:{header}},detail:{value:target}});
    assert.equal(view.mapRows.find(row=>row.header==='SALARIO').sample,'oculto');assert.equal(view.mapRows.find(row=>row.header==='Extra').sample,'oculto');
    assert.equal(view.cannotPreview,true);await view.prevalidate();assert.equal(calls.length,0);
    set('Nombres NOI','HR_Employee_Code__c');assert.equal(view.conflict,true);await view.prevalidate();assert.equal(calls.length,0);
    set('Nombres NOI','HR_First_Name__c');assert.equal(view.cannotPreview,false);assert.equal(view.mapRows.find(row=>row.header==='Nombres NOI').sample,'Li');
    await view.prevalidate();assert.equal(calls.length,2);assert.equal(view.rows.length,2);assert.equal(view.cannotApply,false);
    set('SALARIO','');assert.equal(view.rows.length,0);assert.equal(view.cannotApply,true);set('SALARIO','HR_Current_Salary__c');await view.prevalidate();
    await view.commit();assert.equal(view.complete,true);assert.equal(view.percent,100);assert.deepEqual(progress,[0,50]);assert.equal(view.entries.length,0);
    assert.deepEqual(writes.map(item=>item.columnMapping),[...Array(2)].map(()=>({'Clave':'HR_Employee_Code__c','Nombres NOI':'HR_First_Name__c',SALARIO:'HR_Current_Salary__c'})));
    assert.deepEqual(JSON.parse(writes[0].payload),[{Clave:'AA01','Nombres NOI':'Li',SALARIO:'4362.71'}]);assert.deepEqual(JSON.parse(writes[1].payload),[{}]);
    view.exportFile({currentTarget:{name:'results'}});const report=await blobs[0].text();assert.match(report,/Procesada/);assert.doesNotMatch(report,/4362\.71|7354\.26|no-exportar|AA01|AA02/);
});

test('an interrupted mapped import resumes its pending batch without changing its id or layout',async()=>{
    let attempts=0,begun=0;const batches=[];const make=bulkImporter({validateContainer:()=>true,begin:async()=>{begun++;return 'session';},applyBatch:async args=>{batches.push(args);if(attempts++===0)return [{ok:false,error:'rejected'}];if(attempts===2)throw Error('interrupted');return [{ok:false,error:'invalid'}];}});
    const view=make();view.mapping={folio:'HR_Code__c'};view.rows=[{line:2,values:{folio:'AA'},error:'',previewError:''},{line:3,values:{},previewError:'invalid',error:'invalid'}];view.batches=view.rows.map(row=>[row]);
    await view.commit();assert.equal(view.runId,'session');assert.equal(view.resume,1);assert.equal(view.complete,false);assert.equal(view.cannotApply,false);
    view.select({currentTarget:{value:'employee'}});assert.equal(view.entityKey,'branch');await view.commit();assert.equal(begun,1);assert.equal(view.complete,true);assert.deepEqual(batches[1],batches[2]);
});