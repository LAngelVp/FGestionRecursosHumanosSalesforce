import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import identity from '@salesforce/apex/HR_Operations.identity';
import balanceSummary from '@salesforce/apex/HR_VacationService.balanceSummary';
import myPayslips from '@salesforce/apex/HR_Operations.myPayslips';
import moduleFlags from '@salesforce/apex/HR_PolicyService.moduleFlags';
import helpdesk from '@salesforce/label/c.HR_CORE_HDR_REQUESTS';
import policies from '@salesforce/label/c.HR_CORE_HDR_POLICIES';
import {labels,openDialog,fieldNames,col,validateContainer} from 'c/hrEnterpriseUi';
import mine from '@salesforce/apex/HR_VacationService.mine';
import inbox from '@salesforce/apex/HR_VacationService.inbox';
import request from '@salesforce/apex/HR_VacationService.requestWithProof';
import fileSettings from '@salesforce/apex/HR_EmployeeFiles.settings';
import folio from '@salesforce/schema/HR_Leave_Request__c.HR_Medical_Folio__c';
import beneficiaries from '@salesforce/apex/HR_VacationService.beneficiaries';
import printSettings from '@salesforce/apex/HR_LeaveRequestPDFController.printSettings';
import decide from '@salesforce/apex/HR_VacationService.decideWithComment';
import leaveObject from '@salesforce/schema/HR_Leave_Request__c';
import kind from '@salesforce/schema/HR_Leave_Request__c.HR_Leave_Type__c';
import start from '@salesforce/schema/HR_Leave_Request__c.HR_Start_Date__c';
import end from '@salesforce/schema/HR_Leave_Request__c.HR_End_Date__c';
import comments from '@salesforce/schema/HR_Leave_Request__c.HR_Comments__c';
import stage from '@salesforce/schema/HR_Leave_Request__c.HR_Status__c';
import staff from '@salesforce/schema/HR_Employee__c';
import title from '@salesforce/label/c.HR_EMP_HDR_SELF';
import self from '@salesforce/label/c.HR_EMP_LBL_SELF';
import attendance from '@salesforce/label/c.HR_ASI_HDR_CLOCK';
import vacation from '@salesforce/label/c.HR_VAC_HDR_MINE';
import team from '@salesforce/label/c.HR_APR_HDR_TEAM';
import balance from '@salesforce/label/c.HR_VAC_LBL_BALANCE';
import startLabel from '@salesforce/label/c.HR_VAC_LBL_START';
import endLabel from '@salesforce/label/c.HR_VAC_LBL_END';
import statusLabel from '@salesforce/label/c.HR_VAC_LBL_STATUS';
import submit from '@salesforce/label/c.HR_VAC_BTN_REQUEST';
import accept from '@salesforce/label/c.HR_APR_BTN_ACCEPT';
import reject from '@salesforce/label/c.HR_APR_BTN_REJECT';
import empty from '@salesforce/label/c.HR_VAC_MSG_EMPTY';
import saved from '@salesforce/label/c.HR_VAC_MSG_SAVED';
import invalid from '@salesforce/label/c.HR_VAC_ERR_BALANCE';
import denied from '@salesforce/label/c.HR_APR_ERR_DECISION';
import noIdentity from '@salesforce/label/c.HR_GEN_ERR_IDENTITY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';

export default class HrSelfServicePortal extends LightningElement {
    labels = { ...labels,title, self, attendance, vacation, team, balance, submit, empty, denied, noIdentity, loading,helpdesk,policies };
    fields = { kind, start, end, comments };
    employeeObject = staff; employeeFields = fieldNames('First_Name Last_Name Employee_Code Department Position Manager Shift Work_Modality Hire_Date Tenure_Days'); leaveObject = leaveObject;
    fileColumns=[col(labels.HR_EMP_LBL_NUMBER,'title'),{label:labels.HR_GEN_BTN_PDF,type:'url',fieldName:'url',typeAttributes:{label:labels.HR_GEN_BTN_PDF,target:'_blank'}}];
    modules={}; files={};
    @wire(moduleFlags) flags({data}){this.modules=data||{};this.files={};if(this.modules.payroll)this.loadFiles();}
    async loadFiles(){try{const data=await myPayslips();if(this.modules.payroll)this.files={data};}catch(error){if(this.modules.payroll)this.files={error};}}
    @wire(beneficiaries) teamMembers;
    @wire(fileSettings) fileConfig;
    selectedEmployee;get options(){return (this.teamMembers.data||[]).map(row=>({value:row.Id,label:[row.HR_First_Name__c,row.HR_Last_Name__c].filter(Boolean).join(' ')||row.Name}));}selectEmployee(event){if(validateContainer(event.currentTarget))this.selectedEmployee=event.detail.value;}
    @wire(printSettings) printConfig;
    get leaveRows(){const config=this.printConfig.data;return (this.requests.data||[]).map(r=>({...r,printUrl:config && r.HR_Status__c===config.approved?config.path+r.Id:null,printLabel:config && r.HR_Status__c===config.approved?labels.HR_VAC_BTN_PRINT:''}));}
    get mineColumns(){return [...this.columns,{label:labels.HR_VAC_HDR_PDF,type:'url',fieldName:'printUrl',typeAttributes:{label:{fieldName:'printLabel'},target:'_blank'}}];}
    columns = [{ label: startLabel, fieldName: start.fieldApiName, type: 'date-local' },
        { label: endLabel, fieldName: end.fieldApiName, type: 'date-local' }, { label: statusLabel, fieldName: stage.fieldApiName }];
    teamColumns = [...this.columns, { type: 'action', typeAttributes: { rowActions: [{ label: accept, name: 'accept' }, { label: reject, name: 'reject' }] } }];
    busy = false; message = '';
    @wire(identity) person;
    @wire(balanceSummary) credit;
    @wire(mine) requests;
    @wire(inbox) pending;
    get currentCredit() { return this.credit.data?.[0] || { HR_Entitled_Days__c:0,HR_Taken_Days__c:0,HR_Available_Days__c:0 }; }
    get hasFiles(){return Boolean(this.files.data?.length);}
    get hasMine() { return Boolean(this.requests.data?.length); }
    get hasTeam() { return Boolean(this.pending.data?.length); }
    async dialog(heading,properties,fallback) {
        if (this.busy) return;
        this.busy = true; this.message = '';
        try {
            const result=await openDialog(heading,properties);if(!result?.saved)return;this.message = saved;
            await Promise.all([this.credit, this.requests, this.pending].map(result => refreshApex(result)));
        } catch { this.message = fallback; } finally { this.busy = false; }
    }
    submit() {
        return this.dialog(labels.HR_VAC_BTN_NEW,{objectName:leaveObject.objectApiName,fields:[kind,start,end,comments,folio].map(f=>f.fieldApiName),attachmentMax:this.fileConfig.data?.max,
            options:this.options,selection:this.selectedEmployee||this.person.data?.Id,selectionLabel:labels.HR_VAC_LBL_BENEFICIARY,prompt:labels.HR_ASI_LBL_PIN,promptType:'password',
            requiredFields:[kind,start,end].map(f=>f.fieldApiName),dateRange:[start.fieldApiName,end.fieldApiName],errorLabel:invalid,
            command:async(data,pin,employeeId,file)=>{const id=await request({employeeId,pin,startDate:data[start.fieldApiName],endDate:data[end.fieldApiName],leaveType:data[kind.fieldApiName],comments:data[comments.fieldApiName]||null,folio:data[folio.fieldApiName]||null,fileName:file?.name||null,fileData:file?.data||null});if(!id)throw new Error(labels.HR_ASI_ERR_PIN);return id;}},invalid);
    }
    resolve(event) {
        const { action, row } = event.detail;
        return this.dialog(action.label,{prompt:labels.HR_APR_LBL_COMMENT,promptRequired:action.name!=='accept',promptMax:255,errorLabel:denied,command:(_,comment)=>decide({requestId:row.Id,approve:action.name==='accept',comment})},denied);
    }
}