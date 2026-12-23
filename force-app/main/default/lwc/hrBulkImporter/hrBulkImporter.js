import {LightningElement,wire} from 'lwc';
import {loadScript} from 'lightning/platformResourceLoader';
import excelResource from '@salesforce/resourceUrl/SheetJS';
import configuration from '@salesforce/apex/HR_BulkImportService.settings';
import preview from '@salesforce/apex/HR_BulkImportService.previewPlanned';
import begin from '@salesforce/apex/HR_BulkImportService.startImport';
import applyBatch from '@salesforce/apex/HR_BulkImportService.applyBatch';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import {core,rules,issue,messages,validateContainer} from 'c/hrEnterpriseUi';
import {readCsv,planRows,csvOutput} from './csv';
import branch from '@salesforce/label/c.HR_ASI_LBL_BRANCH';
import code from '@salesforce/label/c.HR_EMP_LBL_CODE';
import parent from '@salesforce/label/c.HR_ORG_ERR_IMPORT_PARENT';
import template from '@salesforce/label/c.HR_ORG_BTN_TEMPLATE';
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
    labels={template,apply,download,file,line,code,result,previous,next};steps=[{value:'branches',label:branch},{value:'departments',label:core.LBL_DEPARTMENT},{value:'positions',label:core.LBL_POSITION},{value:'employees',label:core.LBL_EMPLOYEE}];
    step=0;rows=[];batches=[];busy=false;error='';complete=false;page=0;runId;resume=0;fileName='';
    @wire(configuration) config;
    get kind(){return this.steps[this.step].value;}get heading(){return this.steps[this.step].label;}get headers(){return this.config.data?.schemas[this.kind]?.split(',')||[];}
    get limits(){return this.config.data?.limits;}get locked(){return !admin||this.busy||!this.limits;}get lockFile(){return this.locked||Boolean(this.runId&&!this.complete);}
    get first(){return this.lockFile||this.step===0;}get last(){return this.lockFile||this.step===this.steps.length-1||Boolean(this.rows.length&&!this.complete);}
    get cannotApply(){return this.locked||this.complete||!this.rows.some(row=>!row.error);}get noDownload(){return this.locked||!this.rows.length;}
    get visibleRows(){const size=this.limits?.preview||1;return this.rows.slice(this.page*size,(this.page+1)*size);}
    get firstPage(){return this.page===0;}get lastPage(){return !this.limits||(this.page+1)*this.limits.preview>=this.rows.length;}
    get fault(){return this.error||(this.config.error?core.ERR_ACCESS:'');}get totals(){const ok=this.rows.filter(row=>!row.error).length;return this.rows.length?summary.replace('{0}',this.rows.length).replace('{1}',ok).replace('{2}',this.rows.length-ok):'';}
    reset(){this.rows=[];this.batches=[];this.resume=0;this.runId=null;this.complete=false;this.error='';this.page=0;this.fileName='';}
    back(){if(!this.first){this.reset();this.step--;}}forward(){if(!this.last){this.reset();this.step++;}}priorPage(){if(!this.firstPage)this.page--;}nextPage(){if(!this.lastPage)this.page++;}
    engine(){
        if(!sheetPromise)sheetPromise=loadSheet(this).catch(failure=>{sheetPromise=undefined;throw failure;});
        return sheetPromise;
    }
    async choose(event){if(this.lockFile)return;this.reset();const control=event.currentTarget,selected=control.files?.[0];if(!selected)return;
        const bad=!selected.size||selected.size>this.limits.bytes||!selected.name.toLowerCase().endsWith('.csv');if(!validateContainer(control,{problemFor:()=>bad?core.ERR_DATA:''}))return;
        this.busy=true;try{const engine=await this.engine(),text=await selected.text();const entries=readCsv(engine,text,this.headers,this.limits.rows,core.ERR_DATA);
            const batches=planRows(entries,this.kind,{rules,issue,messages},{duplicate,parent},this.limits.batch);const accepted=new Set(),fileCodes=new Set(entries.map(entry=>entry.code));
            for(const batch of batches){for(const entry of batch){if(!entry.invalid&&entry.boss&&fileCodes.has(entry.boss)&&!accepted.has(entry.boss))entry.invalid=parent;}
                const values=batch.map(entry=>entry.invalid?{}:entry.values);const plannedManagers=[...new Set(batch.filter(entry=>!entry.invalid&&accepted.has(entry.boss)).map(entry=>entry.boss))];
                const findings=await preview({kind:this.kind,payload:JSON.stringify(values),plannedManagers});if(findings.length!==batch.length)throw Error(core.ERR_DATA);
                batch.forEach((entry,index)=>{entry.error=entry.invalid||findings[index].error||'';entry.status=entry.error||valid;if(!entry.error)accepted.add(entry.code);});}
            this.rows=entries;this.batches=batches;this.fileName=selected.name;
        }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
    async commit(){if(this.cannotApply||!validateContainer(this.template))return;this.busy=true;this.error='';try{
        if(!this.runId)this.runId=await begin({kind:this.kind,total:this.rows.length});let offset=this.batches.slice(0,this.resume).reduce((total,part)=>total+part.length,0);
        while(this.resume<this.batches.length){const batch=this.batches[this.resume],values=batch.map(entry=>entry.invalid?{}:entry.values);const findings=await applyBatch({runId:this.runId,startAt:offset,payload:JSON.stringify(values)});if(findings.length!==batch.length)throw Error(core.ERR_DATA);
            batch.forEach((entry,index)=>{entry.error=entry.invalid||findings[index].error||'';entry.status=entry.error||processed;});offset+=batch.length;this.resume++;this.rows=[...this.rows];}this.complete=true;
        }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
    exportFile(event){if(this.locked)return;this.error='';try{const report=event.currentTarget.name==='results';const cells=report?[[line,code,result],...this.rows.map(row=>[row.line,row.code,row.status])]:[this.headers];
        const url=URL.createObjectURL(new Blob([csvOutput(cells)],{type:'text/plain'}));try{const link=this.template.querySelector('[data-download]');link.href=url;link.download=this.kind+(report?'-result':'')+'.csv';link.click();}finally{setTimeout(()=>URL.revokeObjectURL(url),0);}
        }catch{this.error=core.ERR_DATA;}}
}