import {LightningElement,wire} from 'lwc';
import {loadScript} from 'lightning/platformResourceLoader';
import excelResource from '@salesforce/resourceUrl/SheetJS';
import configuration from '@salesforce/apex/HR_BulkImportService.getEntitySchema';
import preview from '@salesforce/apex/HR_BulkImportService.prevalidateBatch';
import begin from '@salesforce/apex/HR_BulkImportService.startImport';
import applyBatch from '@salesforce/apex/HR_BulkImportService.commitBatch';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import {core,validateContainer} from 'c/hrEnterpriseUi';
import {readCsv,autoMap,templateHeaders,mappingState,sentValues,planRows,csvOutput} from './csv';
import entities from '@salesforce/label/c.HR_ORG_LBL_IMPORT_ENTITIES';
import selectEntity from '@salesforce/label/c.HR_ORG_LBL_IMPORT_ENTITY';
import templateMode from '@salesforce/label/c.HR_ORG_LBL_TEMPLATE_MODE';
import full from '@salesforce/label/c.HR_ORG_LBL_TEMPLATE_FULL';
import requiredOnly from '@salesforce/label/c.HR_ORG_LBL_TEMPLATE_REQUIRED';
import required from '@salesforce/label/c.HR_ORG_LBL_MAP_REQUIRED';
import optional from '@salesforce/label/c.HR_ORG_LBL_MAP_OPTIONAL';
import referenceCode from '@salesforce/label/c.HR_ORG_LBL_MAP_REFERENCE';
import referenceId from '@salesforce/label/c.HR_ORG_LBL_MAP_ID';
import mapTitle from '@salesforce/label/c.HR_ORG_HDR_IMPORT_MAPPING';
import columnLabel from '@salesforce/label/c.HR_ORG_LBL_CSV_COLUMN';
import sample from '@salesforce/label/c.HR_ORG_LBL_CSV_SAMPLE';
import destination from '@salesforce/label/c.HR_ORG_LBL_CSV_TARGET';
import ignored from '@salesforce/label/c.HR_ORG_LBL_MAP_IGNORE';
import hidden from '@salesforce/label/c.HR_ORG_LBL_MAP_HIDDEN';
import assigned from '@salesforce/label/c.HR_ORG_LBL_MAP_ASSIGNED';
import missing from '@salesforce/label/c.HR_ORG_LBL_MAP_MISSING';
import targetClash from '@salesforce/label/c.HR_ORG_ERR_MAP_DUPLICATE';
import validate from '@salesforce/label/c.HR_ORG_BTN_IMPORT_PREVIEW';
import progress from '@salesforce/label/c.HR_ORG_LBL_IMPORT_PROGRESS';
import parent from '@salesforce/label/c.HR_ORG_ERR_IMPORT_PARENT';
import downloadFull from '@salesforce/label/c.HR_ORG_BTN_FULL_TEMPLATE';
import downloadRequired from '@salesforce/label/c.HR_ORG_BTN_REQUIRED_TEMPLATE';
import apply from '@salesforce/label/c.HR_ORG_BTN_IMPORT';
import download from '@salesforce/label/c.HR_ORG_BTN_RESULTS';
import file from '@salesforce/label/c.HR_ORG_LBL_CSV_FILE';
import line from '@salesforce/label/c.HR_ORG_LBL_IMPORT_LINE';
import valid from '@salesforce/label/c.HR_ORG_LBL_IMPORT_VALID';
import processed from '@salesforce/label/c.HR_ORG_LBL_IMPORT_APPLIED';
import result from '@salesforce/label/c.HR_ORG_LBL_IMPORT_RESULT';
import summary from '@salesforce/label/c.HR_ORG_MSG_IMPORT_SUMMARY';
import previous from '@salesforce/label/c.HR_ORG_BTN_PREV';
import next from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import duplicate from '@salesforce/label/c.HR_CORE_ERR_DUPLICATE';

let sheetPromise;
async function loadSheet(component){
    await loadScript(component,excelResource+'/xlsx.full.min.js');
    const sheet=window.XLSX;
    if(typeof sheet?.read!=='function'||typeof sheet?.utils?.sheet_to_json!=='function')throw Error(core.ERR_DATA);
    return sheet;
}

export default class HrBulkImporter extends LightningElement{
    labels={apply,download,file,line,result,previous,next,selectEntity,templateMode,required,optional,mapTitle,columnLabel,sample,destination,ignored,assigned,missing,targetClash,validate,progress};
    entityKey='branch';mode='full';sourceHeaders=[];entries=[];mapping={};protectedHeaders=new Set();rows=[];batches=[];busy=false;error='';complete=false;page=0;mapPage=0;runId;resume=0;fileName='';
    modes=[{value:'full',label:full},{value:'required',label:requiredOnly}];
    get templateAction(){return this.mode==='required'?downloadRequired:downloadFull;}
    get entityOptions(){const captions=entities.split('|');return ['branch','department','position','employee'].map((value,index)=>({value,label:captions[index],selected:value===this.entityKey}));}
    @wire(configuration,{entityKey:'$entityKey'}) config;
    get schema(){return this.config?.data?.entityKey===this.entityKey?this.config.data:null;}
    get fields(){return this.schema?.fields||[];}get limits(){return this.schema?.limits;}get locked(){return !admin||this.busy||!this.schema;}get entityLocked(){return this.busy||Boolean(this.runId&&!this.complete);}get lockFile(){return this.locked||this.entityLocked;}
    get requiredFields(){return this.fields.filter(field=>field.required);}get optionalCount(){return this.fields.length-this.requiredFields.length;}
    get hasMapping(){return this.sourceHeaders.length>0;}get state(){return mappingState(this.fields,this.mapping);}get conflict(){return this.state.duplicate;}
    get requiredBadges(){const counts=this.state.counts;return this.requiredFields.map(field=>{const ok=counts.get(field.apiName)===1;return {key:field.apiName,label:field.label+': '+(ok?assigned:missing),style:ok?'slds-badge slds-theme_success':'slds-badge slds-theme_warning'};});}
    get options(){return [{value:'',label:ignored},...this.fields.map(field=>({value:field.apiName,label:(field.required?'* ':'')+field.label,description:field.referenceMode==='code'?referenceCode:field.referenceMode==='id'?referenceId:field.required?required:optional}))];}
    get mapRows(){const size=this.limits?.preview||1,fields=new Map(this.fields.map(field=>[field.apiName,field]));return this.sourceHeaders.slice(this.mapPage*size,(this.mapPage+1)*size).map(header=>{const target=this.mapping[header],field=fields.get(target);return {header,target,inputLabel:destination+': '+header,sample:!field||field.sensitive||this.protectedHeaders.has(header)?hidden:String(this.entries[0]?.values[header]||'').slice(0,this.limits.sampleLength)};});}
    get firstMap(){return this.mapPage===0;}get lastMap(){return !this.limits||(this.mapPage+1)*this.limits.preview>=this.sourceHeaders.length;}
    get cannotPreview(){const state=this.state;return this.lockFile||Boolean(this.runId)||!this.entries.length||state.missing.length>0||state.duplicate;}
    get mappingLocked(){return this.locked||Boolean(this.runId);}get showMapPager(){return this.hasMapping&&this.sourceHeaders.length>this.limits?.preview;}get showRowPager(){return this.rows.length>this.limits?.preview;}
    get cannotApply(){return this.locked||this.complete||(!this.runId&&!this.rows.some(row=>!row.error));}get noDownload(){return this.locked||!this.rows.length;}
    get percent(){return this.complete?100:this.batches.length?Math.round(100*this.resume/this.batches.length):0;}
    get visibleRows(){const size=this.limits?.preview||1;return this.rows.slice(this.page*size,(this.page+1)*size);}
    get firstPage(){return this.page===0;}get lastPage(){return !this.limits||(this.page+1)*this.limits.preview>=this.rows.length;}
    get fault(){return this.error||(this.config?.error?core.ERR_ACCESS:'');}get totals(){const ok=this.rows.filter(row=>!row.error).length;return this.rows.length?summary.replace('{0}',this.rows.length).replace('{1}',ok).replace('{2}',this.rows.length-ok):'';}
    clearPreview(){this.rows=[];this.batches=[];this.resume=0;this.runId=null;this.complete=false;this.error='';this.page=0;}
    reset(){this.clearPreview();this.sourceHeaders=[];this.entries=[];this.mapping={};this.protectedHeaders=new Set();this.mapPage=0;this.fileName='';}
    select(event){const key=event.currentTarget.value;if(!this.entityLocked&&this.entityKey!==key&&this.entityOptions.some(option=>option.value===key)){this.reset();this.entityKey=key;}}
    changeMode(event){if(this.modes.some(option=>option.value===event.detail.value))this.mode=event.detail.value;}
    assign(event){const header=event.currentTarget.dataset.header,target=event.detail.value;if(this.lockFile||this.runId||!this.sourceHeaders.includes(header)||(target&&!this.fields.some(field=>field.apiName===target)))return;
        this.clearPreview();this.mapping={...this.mapping,[header]:target};if(this.fields.some(field=>field.apiName===target&&field.sensitive))this.protectedHeaders.add(header);}
    priorPage(){if(!this.firstPage)this.page--;}nextPage(){if(!this.lastPage)this.page++;}priorMap(){if(!this.firstMap)this.mapPage--;}nextMap(){if(!this.lastMap)this.mapPage++;}
    engine(){
        if(!sheetPromise)sheetPromise=loadSheet(this).catch(failure=>{sheetPromise=undefined;throw failure;});
        return sheetPromise;
    }
    async choose(event){if(this.lockFile)return;this.reset();const control=event.currentTarget,selected=control.files?.[0];if(!selected)return;
        const bad=!selected.size||selected.size>this.limits.bytes||!selected.name.toLowerCase().endsWith('.csv');if(!validateContainer(control,{problemFor:()=>bad?core.ERR_DATA:''}))return;
        this.busy=true;try{const engine=await this.engine(),text=await selected.text();const {headers,entries}=readCsv(engine,text,this.limits,core.ERR_DATA);
            this.sourceHeaders=headers;this.entries=entries;this.mapping={...autoMap(headers,this.fields)};this.protectedHeaders=new Set(headers.filter(header=>this.fields.some(field=>field.apiName===this.mapping[header]&&field.sensitive)));this.fileName=selected.name;
        }catch{this.error=core.ERR_DATA;}finally{this.busy=false;control.value='';}}
    get columnMapping(){return Object.fromEntries(Object.entries(this.mapping).filter(([,target])=>target));}
    async prevalidate(){if(this.cannotPreview||!validateContainer(this.template))return;this.clearPreview();this.busy=true;try{
            const mapping=this.columnMapping,entries=this.entries.map(entry=>({line:entry.line,values:entry.values}));
            const batches=planRows(entries,this.fields,mapping,this.schema.hierarchyField,{duplicate,parent,invalid:core.ERR_DATA},this.limits);const accepted=new Set(),fileCodes=new Set(entries.map(entry=>entry.code));
            for(const batch of batches){for(const entry of batch){if(!entry.invalid&&entry.boss&&fileCodes.has(entry.boss)&&!accepted.has(entry.boss))entry.invalid=parent;}
                const values=batch.map(entry=>sentValues(entry,mapping)),plannedParents=[...new Set(batch.filter(entry=>!entry.invalid&&accepted.has(entry.boss)).map(entry=>entry.boss))];
                const findings=await preview({entityKey:this.entityKey,columnMapping:mapping,payload:JSON.stringify(values),plannedParents});if(findings.length!==batch.length)throw Error(core.ERR_DATA);
                batch.forEach((entry,index)=>{entry.previewError=entry.invalid||(findings[index].ok?'':findings[index].error||core.ERR_DATA);entry.error=entry.previewError;entry.status=entry.error||valid;if(!entry.error)accepted.add(entry.code);});}
            this.rows=entries;this.batches=batches;
        }catch{this.error=core.ERR_DATA;}finally{this.busy=false;}}
    async commit(){if(this.cannotApply||!validateContainer(this.template))return;this.busy=true;this.error='';try{
        if(!this.runId)this.runId=await begin({kind:this.entityKey,total:this.rows.length});let offset=this.batches.slice(0,this.resume).reduce((total,part)=>total+part.length,0);const mapping=this.columnMapping;
        while(this.resume<this.batches.length){const batch=this.batches[this.resume],values=batch.map(entry=>entry.previewError?{}:sentValues(entry,mapping));const findings=await applyBatch({runId:this.runId,startAt:offset,columnMapping:mapping,payload:JSON.stringify(values)});if(findings.length!==batch.length)throw Error(core.ERR_DATA);
            batch.forEach((entry,index)=>{entry.error=entry.previewError||(findings[index].ok?'':findings[index].error||core.ERR_DATA);entry.status=entry.error||processed;});offset+=batch.length;this.resume++;this.rows=[...this.rows];}this.complete=true;
        this.rows=this.rows.map(({line:rowLine,status,error})=>({line:rowLine,status,error}));this.entries=[];this.sourceHeaders=[];this.batches=[];this.mapping={};
        }catch{this.error=core.ERR_DATA;}finally{this.busy=false;}}
    exportFile(event){if(this.locked)return;this.error='';try{const report=event.currentTarget.name==='results';const cells=report?[[line,result],...this.rows.map(row=>[row.line,row.status])]:[templateHeaders(this.fields,this.mode==='required')];
        const url=URL.createObjectURL(new Blob([csvOutput(cells)],{type:'text/plain'}));try{const link=this.template.querySelector('[data-download]');link.href=url;link.download=this.entityKey+(report?'-result':'')+'.csv';link.click();}finally{setTimeout(()=>URL.revokeObjectURL(url),0);}
        }catch{this.error=core.ERR_DATA;}}
}