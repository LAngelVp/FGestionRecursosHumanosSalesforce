import { LightningElement, wire } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { refreshApex } from '@salesforce/apex';
import sheetjs from '@salesforce/resourceUrl/SheetJS';
import calculate from '@salesforce/apex/HR_PayrollConsoleController.start';
import summary from '@salesforce/apex/HR_PayrollConsoleController.summary';
import concepts from '@salesforce/apex/HR_PayrollConsoleController.concepts';
import exportConcepts from '@salesforce/apex/HR_PayrollConsoleController.exportConcepts';
import closePeriod from '@salesforce/apex/HR_PayrollConsoleController.closePeriod';
import {labels,openDialog,fieldNames,col,validateContainer} from 'c/hrEnterpriseUi';
import period from '@salesforce/schema/HR_Payroll_Period__c';
import grossField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Total_Perceptions__c';
import deductionsField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Total_Deductions__c';
import netField from '@salesforce/schema/HR_Payroll_Receipt__c.HR_Net_Pay__c';
import title from '@salesforce/label/c.HR_NOM_HDR_CONSOLE';
import periodLabel from '@salesforce/label/c.HR_NOM_LBL_PERIOD';
import gross from '@salesforce/label/c.HR_NOM_LBL_GROSS';
import deductions from '@salesforce/label/c.HR_NOM_LBL_DEDUCTIONS';
import net from '@salesforce/label/c.HR_NOM_LBL_NET';
import number from '@salesforce/label/c.HR_EMP_LBL_NUMBER';
import startLabel from '@salesforce/label/c.HR_NOM_BTN_CALCULATE';
import exportLabel from '@salesforce/label/c.HR_NOM_BTN_EXPORT';
import refresh from '@salesforce/label/c.HR_NOM_BTN_REFRESH';
import started from '@salesforce/label/c.HR_NOM_MSG_STARTED';
import error from '@salesforce/label/c.HR_NOM_ERR_RUN';

export default class HrPayrollConsole extends LightningElement {
    labels = { ...labels,title, periodLabel, startLabel, exportLabel, refresh, error };
    objectName = period.objectApiName; periodId; busy = false; message = ''; library;
    exportColumns = [{ label: number, fieldName: 'Name' }, { label: gross, fieldName: grossField.fieldApiName, type: 'currency' },
        { label: deductions, fieldName: deductionsField.fieldApiName, type: 'currency' }, { label: net, fieldName: netField.fieldApiName, type: 'currency' }];
    columns=[...this.exportColumns,{type:'button',typeAttributes:{label:labels.HR_NOM_BTN_LINES,name:'detail',variant:'base'}},
        {label:labels.HR_GEN_BTN_PDF,fieldName:'pdf',type:'url',typeAttributes:{label:{fieldName:'pdfLabel'},target:'_blank'}}];
    state={}; timer;
    @wire(summary, { periodId: '$periodId' }) wiredState(result){this.state=result;this.schedule();}
    schedule(){clearTimeout(this.timer);const delay=this.state.data?.monitorMs;if(!delay||!this.isConnected||!this.periodId)return;
        this.timer=setTimeout(async()=>{try{await refreshApex(this.state);this.schedule();}catch{this.message=error;}},delay);}
    connectedCallback(){this.schedule();}
    disconnectedCallback(){clearTimeout(this.timer);}
    get rows(){return (this.state.data?.receipts||[]).map(row=>({...row,pdf:row.HR_File_Id__c?this.state.data.downloadPath+row.HR_File_Id__c:null,pdfLabel:row.HR_File_Id__c?labels.HR_GEN_BTN_PDF:''}));}
    get canClose(){return Boolean(this.state.data?.canClose);}
    get progress(){const s=this.state.data;return s?.total ? Math.round(100*s.done/s.total):0;}
    async create(){const r=await openDialog(labels.HR_NOM_BTN_NEW,{objectName:this.objectName,fields:fieldNames('Name Frequency Start_Date End_Date Payment_Date Country_Code'),requiredFields:fieldNames('Name Frequency Start_Date End_Date Payment_Date Country_Code')});if(r?.saved){this.periodId=r.id;this.message=labels.HR_GEN_MSG_SAVED;}}
    async detail(event){try{const rows=await concepts({receiptId:event.detail.row.Id});await openDialog(labels.HR_NOM_HDR_LINES,{tableRows:rows,tableColumns:[col(labels.HR_NOM_LBL_CONCEPT,'HR_Concept_Name__c'),col(labels.HR_VAC_LBL_TYPE,'HR_Line_Type__c'),col(labels.HR_NOM_LBL_AMOUNT,'HR_Total_Amount__c','currency')]});}catch{this.message=error;}}
    get disabled() { return this.busy || !this.periodId; }
    get hasRows() { return this.rows.length > 0; }
    select(event) { if(!validateContainer(event.currentTarget))return;this.periodId = event.detail.recordId || undefined; this.message = ''; }
    async command(event) {
        if (this.disabled || !validateContainer(this.template)) return;
        const action = event.currentTarget.name;
        this.busy = true; this.message = '';
        try {
            if (action === 'calculate') { await calculate({ periodId: this.periodId }); this.message = started; }
            if(action==='close'){const r=await openDialog(labels.HR_NOM_BTN_CLOSE,{command:()=>closePeriod({periodId:this.periodId})});if(r?.saved)this.message=labels.HR_GEN_MSG_SAVED;}
            await refreshApex(this.state);
            if (action === 'export') {
                if (!this.library) this.library = loadScript(this, sheetjs + '/xlsx.full.min.js');
                await this.library;
                const excel = window.XLSX, book = excel.utils.book_new();
                const rows = [this.exportColumns.map(column => column.label), ...this.rows.map(row => this.exportColumns.map(column => row[column.fieldName]))];
                excel.utils.book_append_sheet(book, excel.utils.aoa_to_sheet(rows), net);
                const names=new Map(this.rows.map(row=>[row.Id,row.Name]));const details=await exportConcepts({periodId:this.periodId});
                excel.utils.book_append_sheet(book,excel.utils.aoa_to_sheet([[number,labels.HR_NOM_LBL_CONCEPT,labels.HR_VAC_LBL_TYPE,labels.HR_NOM_LBL_AMOUNT],...details.map(row=>[names.get(row.HR_Payroll_Receipt__c),row.HR_Concept_Name__c,row.HR_Line_Type__c,row.HR_Total_Amount__c])]),labels.HR_NOM_HDR_LINES);
                excel.writeFile(book, `${title}.xlsx`, { bookType: 'xlsx' });
            }
        } catch { this.message = error; this.library = undefined; } finally { this.busy = false; }
    }
}