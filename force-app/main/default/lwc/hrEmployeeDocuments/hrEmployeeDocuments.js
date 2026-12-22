import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import state from '@salesforce/schema/HR_Contract__c.HR_Status__c';
import stages from '@salesforce/apex/HR_ContractHandler.stages';
import transition from '@salesforce/apex/HR_ContractHandler.transition';
import manage from '@salesforce/customPermission/HR_Manage_Enterprise';
import { labels,openDialog } from 'c/hrEnterpriseUi';
import { NavigationMixin } from 'lightning/navigation';
import { RefreshEvent } from 'lightning/refresh';
import contract from '@salesforce/schema/HR_Contract__c';
import title from '@salesforce/label/c.HR_EMP_HDR_DOCUMENTS';
import upload from '@salesforce/label/c.HR_EMP_LBL_UPLOAD';
import files from '@salesforce/label/c.HR_EMP_BTN_FILES';

export default class HrEmployeeDocuments extends NavigationMixin(LightningElement) {
    @api recordId;
    @api section='all';
    get contractId(){return this.section==='employee'?undefined:this.recordId;}
    get showPath(){return this.section==='all'||this.section==='path';}
    get showDetail(){return this.section==='all'||this.section==='detail';}
    get showDocuments(){return this.section==='all'||this.section==='files';}
    get employeePage(){return this.section==='employee';}
    get manageDossier(){return Boolean(manage);}
    async edit(){const result=await openDialog(labels.HR_GEN_BTN_EDIT,{objectName:this.employeePage?'HR_Employee__c':this.contractObject,recordId:this.recordId});if(result?.saved)await notifyRecordUpdateAvailable([{recordId:this.recordId}]);}
    contractObject = contract.objectApiName;
    labels = { ...labels,title, upload, files }; message='';
    @wire(stages) config;
    @wire(getRecord,{recordId:'$contractId',fields:[state]}) contract;
    get current(){return getFieldValue(this.contract.data,state)||this.config.data?.ContractDraft;}
    get steps(){const c=this.config.data;if(!c)return [];const ended=this.current===c.ContractEnded;return [
        [c.ContractDraft,labels.HR_GEN_LBL_DRAFT],[c.ContractActive,labels.HR_GEN_LBL_ACTIVE],[c.ContractSigned,labels.HR_GEN_LBL_SIGNED],
        [ended?c.ContractEnded:c.ContractExpired,ended?labels.HR_GEN_LBL_TERMINATED:labels.HR_GEN_LBL_EXPIRED]].map(([value,label])=>({value,label}));}
    get actions(){const c=this.config.data;if(!manage||!c)return [];const options=this.current===c.ContractDraft?[[c.ContractActive,labels.HR_EMP_BTN_ACTIVATE]]:
        this.current===c.ContractActive?[[c.ContractSigned,labels.HR_EMP_BTN_SIGN],[c.ContractExpired,labels.HR_EMP_BTN_EXPIRE],[c.ContractEnded,labels.HR_EMP_BTN_TERMINATE]]:
        this.current===c.ContractSigned?[[c.ContractExpired,labels.HR_EMP_BTN_EXPIRE],[c.ContractEnded,labels.HR_EMP_BTN_TERMINATE]]:[];return options.map(([value,label])=>({value,label}));}
    async change(event){const status=event.currentTarget.name;const result=await openDialog(event.currentTarget.label,{command:()=>transition({contractId:this.recordId,status})});
        if(result?.saved){await notifyRecordUpdateAvailable([{recordId:this.recordId}]);this.message=labels.HR_GEN_MSG_SAVED;this.refreshFiles();}}
    refreshFiles() { this.dispatchEvent(new RefreshEvent()); }
    openFiles() {
        this[NavigationMixin.Navigate]({ type: 'standard__recordRelationshipPage', attributes: {
            recordId: this.recordId, objectApiName: contract.objectApiName,
            relationshipApiName: 'AttachedContentDocuments', actionName: 'view'
        } });
    }
}