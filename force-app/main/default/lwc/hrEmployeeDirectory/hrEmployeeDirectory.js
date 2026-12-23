import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import directory from '@salesforce/apex/HR_DirectoryController.page';
import previousLabel from '@salesforce/label/c.HR_ORG_BTN_PREV';
import nextLabel from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import filters from '@salesforce/apex/HR_DirectoryController.filters';
import { refreshApex } from '@salesforce/apex';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import canManage from '@salesforce/customPermission/HR_Manage_Enterprise';
import position from '@salesforce/schema/HR_Position__c';
import statusField from '@salesforce/schema/HR_Employee__c.HR_Status__c';
import {labels,col,fullNameColumn,photoColumn,rowActions,action,openDialog,fieldNames,choice,controlProps,validateContainer} from 'c/hrEnterpriseUi';
import department from '@salesforce/schema/HR_Department__c';
import employee from '@salesforce/schema/HR_Employee__c';

export default class HrEmployeeDirectory extends NavigationMixin(LightningElement) {
    controls=controlProps;
    cursors=[null];previousLabel=previousLabel;nextLabel=nextLabel;
    get cursor(){return this.cursors[this.cursors.length-1];}get firstPage(){return this.cursors.length===1;}get lastPage(){return !this.result.data?.afterId;}
    previous(){if(!this.firstPage)this.cursors=this.cursors.slice(0,-1);}next(){const id=this.result.data?.afterId;if(id&&id!==this.cursor)this.cursors=[...this.cursors,id];}
    labels = labels; canManage = Boolean(canManage); positionObject = position.objectApiName;
    departmentObject = department.objectApiName;
    columns = [photoColumn,col(labels.HR_EMP_LBL_CODE,'code'), fullNameColumn, col(labels.HR_EMP_LBL_DEPARTMENT,'department'),
        col(labels.HR_EMP_LBL_POSITION,'position'), col(labels.HR_EMP_LBL_MANAGER,'manager'), col(labels.HR_EMP_LBL_MODE,'modality'),
        col(labels.HR_EMP_LBL_HIRE,'hired','date-local'), col(labels.HR_VAC_LBL_STATUS,'status'), rowActions([action(labels.HR_EMP_BTN_RECORD,'detail'),
            ...(canManage ? [action(labels.HR_GEN_BTN_EDIT,'edit'),action(labels.HR_EMP_BTN_STATUS,'status')] : [])])];
    draft = ''; surname = ''; departmentId = null; positionId = null; status = ''; message = '';
    @wire(getObjectInfo,{objectApiName:employee}) info;
    @wire(filters) lookups;
    get useUnitPicker(){return Boolean(this.lookups.error || this.lookups.data?.moreUnits);}
    get useJobPicker(){return Boolean(this.lookups.error || this.lookups.data?.moreJobs);}
    get units(){return [{label:labels.HR_GEN_LBL_ALL,value:''},...(this.lookups.data?.units||[]).map(r=>({label:r.Name,value:r.Id}))];}
    get jobs(){return [{label:labels.HR_GEN_LBL_ALL,value:''},...(this.lookups.data?.jobs||[]).filter(r=>!this.departmentId||r.HR_Department__c===this.departmentId).map(r=>({label:r.Name,value:r.Id}))];}
    @wire(getPicklistValues,{recordTypeId:'$info.data.defaultRecordTypeId',fieldApiName:statusField}) stages;
    get options() { return [{label:labels.HR_GEN_LBL_ALL,value:''}, ...(this.stages.data?.values || [])]; }
    @wire(directory, { text: '$surname', departmentId: '$departmentId', positionId:'$positionId', status:'$status', byLevel:false, managerId:null,afterId:'$cursor' }) result;
    get rows() { return (this.result.data?.rows || []).map(row=>({...row,modality:row.modality ? choice(row.modality) : ''})); }

    get hasRows() { return Boolean(this.result.data?.rows.length); }
    changeSurname(event) { this.draft = event.target.value; }
    changeDepartment(event) { if(!validateContainer(event.currentTarget))return;this.cursors=[null];this.departmentId = event.detail.recordId || event.detail.value || null; this.positionId=null; }
    changePosition(event) { if(validateContainer(event.currentTarget)){this.cursors=[null];this.positionId = event.detail.recordId || event.detail.value || null;} }
    changeStatus(event) { if(validateContainer(event.currentTarget)){this.cursors=[null];this.status = event.detail.value;} }
    submitSearch(event) { event.preventDefault(); if(validateContainer(event.currentTarget)){this.cursors=[null];this.surname = this.draft.trim();} }
    async create() { await this.edit(null, 'new'); }
    async edit(recordId, mode) {
        if (!this.canManage) return;
        const result = await openDialog(mode==='new'?labels.HR_EMP_BTN_NEW:mode==='status'?labels.HR_EMP_BTN_STATUS:labels.HR_GEN_BTN_EDIT,{
            objectName:employee.objectApiName,recordId:recordId || undefined,
            fields:mode==='status'?fieldNames('Status Termination_Date Termination_Reason'):undefined });
        if(result?.saved){this.message=labels.HR_GEN_MSG_SAVED;await refreshApex(this.result);}
    }
    openRecord(event) {
        const {row,action:command}=event.detail;
        if(command.name!=='detail'){this.edit(row.Id,command.name);return;}
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: row.Id, objectApiName: employee.objectApiName, actionName: 'view'
        } });
    }
}