import {LightningElement,api,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import panel from '@salesforce/apex/HR_OffboardingService.panel';
import start from '@salesforce/apex/HR_OffboardingService.start';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import {labels,openDialog,fieldNames} from 'c/hrEnterpriseUi';
import begin from '@salesforce/label/c.HR_ONB_BTN_EXIT';
import assign from '@salesforce/label/c.HR_ONB_BTN_ASSET';
import assets from '@salesforce/label/c.HR_ONB_HDR_ASSETS';
import tasks from '@salesforce/label/c.HR_ONB_HDR_TASKS';
import assetEdit from '@salesforce/label/c.HR_ONB_BTN_ASSET_STATE';
import taskEdit from '@salesforce/label/c.HR_ONB_BTN_TASK_STATE';
import saved from '@salesforce/label/c.HR_ONB_MSG_EXIT';
export default class HrLifecyclePanel extends LightningElement {
    @api recordId;admin=admin;labels={...labels,begin,assign,assets,tasks,assetEdit,taskEdit};busy=false;message='';@wire(panel,{employeeId:'$recordId'}) model;
    async exit(){if(this.busy)return;this.busy=true;try{const result=await openDialog(begin,{command:()=>start({employeeId:this.recordId})});if(result?.saved){this.message=saved;await refreshApex(this.model);}}catch(failure){this.message=failure?.body?.message||labels.HR_GEN_ERR_SAVE;}finally{this.busy=false;}}
    async edit(event){const id=event.currentTarget.dataset.id,task=event.currentTarget.dataset.type==='task';const props={objectName:task?'HR_Lifecycle_Task__c':'HR_Asset_Assignment__c',recordId:id,fields:fieldNames(task?'Assigned_User Due_Date Status Notes':id?'Status Return_Date Commercial_Value Condition':'Name Employee Category Serial_Number Assigned_Date Commercial_Value Condition'),defaults:id?{}:{HR_Employee__c:this.recordId},disabledFields:id?[]:['HR_Employee__c']};const r=await openDialog(task?taskEdit:id?assetEdit:assign,props);if(r?.saved)await refreshApex(this.model);}
}