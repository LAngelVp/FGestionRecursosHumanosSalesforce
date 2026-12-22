import {LightningElement,api,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import {notifyRecordUpdateAvailable} from 'lightning/uiRecordApi';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import object from '@salesforce/schema/HR_Service_Request__c';
import list from '@salesforce/apex/HR_ServiceRequestService.requests';
import employees from '@salesforce/apex/HR_ServiceRequestService.employees';
import workflow from '@salesforce/apex/HR_ServiceRequestService.workflow';
import submit from '@salesforce/apex/HR_ServiceRequestService.submit';
import resolve from '@salesforce/apex/HR_ServiceRequestService.resolve';
import approve from '@salesforce/label/c.HR_APR_BTN_ACCEPT';
import reject from '@salesforce/label/c.HR_APR_BTN_REJECT';
import {core,employeeOptions,fieldNames,openDialog,validateContainer} from 'c/hrEnterpriseUi';

export default class HrServiceRequests extends LightningElement{
    @api recordId;object=object;labels={...core,approve,reject};selected;busy=false;error='';
    detailFields=fieldNames('Employee Request_Type Status Details Proposed_Value Requested_By Resolution_Notes Resolved_By Resolved_Date');
    @wire(list) requests;@wire(employees) staff;@wire(workflow) flow;
    get options(){return employeeOptions(this.staff.data).filter(row=>!this.recordId||row.value===this.recordId);}
    get choices(){return (this.requests.data||[]).filter(row=>!this.recordId||row.HR_Employee__c===this.recordId).map(row=>({label:row.Name,value:row.Id}));}
    get row(){return (this.requests.data||[]).find(row=>row.Id===this.selected&&(!this.recordId||row.HR_Employee__c===this.recordId));}
    get canResolve(){return Boolean(admin&&this.row&&this.flow.data&&[this.flow.data.open,this.flow.data.review].includes(this.row.HR_Status__c));}
    get canReview(){return this.canResolve&&this.row.HR_Status__c===this.flow.data.open;}
    get allowLetter(){return Boolean(this.row&&this.flow.data&&this.row.HR_Status__c===this.flow.data.approved&&this.row.HR_Request_Type__c===this.flow.data.letter);}
    get empty(){return this.requests.data&&!this.choices.length;}get fault(){return this.error||((this.requests.error||this.staff.error||this.flow.error)?core.ERR_ACCESS:'');}
    select(event){if(!validateContainer(event.currentTarget))return;this.selected=event.detail.value;this.error='';}
    async create(){if(this.busy)return;this.busy=true;this.error='';try{
        const result=await openDialog(core.BTN_REQUEST,{objectName:object.objectApiName,fields:fieldNames('Request_Type Details Proposed_Value'),requiredFields:fieldNames('Request_Type Details'),options:this.options,selection:this.recordId||this.options[0]?.value,selectionLabel:core.LBL_EMPLOYEE,
            command:(data,unused,employeeId)=>submit({employeeId,requestType:data.HR_Request_Type__c,details:data.HR_Details__c,proposedValue:data.HR_Proposed_Value__c||null})});
        if(result?.saved){await refreshApex(this.requests);this.selected=result.id;}
    }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
    async decide(event){if(this.busy||!this.canResolve)return;const decision=event.currentTarget.name,requestId=this.selected;this.busy=true;this.error='';try{
        const employeeId=this.row.HR_Employee__c;const result=await openDialog(event.currentTarget.label,{prompt:core.LBL_NOTES,promptRequired:decision==='no',promptMax:1000,command:(unused,notes)=>resolve({requestId,decision,notes})});if(result?.saved)await Promise.all([refreshApex(this.requests),notifyRecordUpdateAvailable([{recordId:requestId},{recordId:employeeId}])]);
    }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
}