import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import directory from '@salesforce/apex/HR_DirectoryController.page';
import { refreshApex } from '@salesforce/apex';
import canManage from '@salesforce/customPermission/HR_Manage_Enterprise';
import department from '@salesforce/schema/HR_Department__c';
import position from '@salesforce/schema/HR_Position__c';
import {labels,orgColumns,fullNameColumn,photoColumn,col,openDialog,choice,validateContainer} from 'c/hrEnterpriseUi';
import employee from '@salesforce/schema/HR_Employee__c';
import title from '@salesforce/label/c.HR_ORG_HDR_CHART';
import previousLabel from '@salesforce/label/c.HR_ORG_BTN_PREV';
import nextLabel from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import teamLabel from '@salesforce/label/c.HR_ORG_LBL_DIRECT_TEAM';
import error from '@salesforce/label/c.HR_EMP_ERR_DIRECTORY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';
import empty from '@salesforce/label/c.HR_EMP_MSG_EMPTY';

export default class HrOrgChart extends NavigationMixin(LightningElement) {
    labels = { ...labels,title,previousLabel,nextLabel,teamLabel,error,loading,empty };departmentObject=department.objectApiName;employeeObject=employee.objectApiName;canManage=Boolean(canManage);
    departmentId=null;managerId=null;trail=[];cursors=[null];columns=[fullNameColumn,photoColumn,...orgColumns,{type:'button-icon',fixedWidth:54,typeAttributes:{name:'team',iconName:'utility:hierarchy',title:teamLabel,alternativeText:teamLabel}}];
    get cursor(){return this.cursors[this.cursors.length-1];}get atRoot(){return !this.managerId;}get byLevel(){return Boolean(this.managerId||!this.departmentId);}
    get firstPage(){return this.cursors.length===1;}get lastPage(){return !this.result.data?.afterId;}
    get location(){return this.trail.map(item=>item.label).filter(Boolean).join(' / ');}
    @wire(directory,{text:'',departmentId:'$departmentId',positionId:null,status:'',byLevel:'$byLevel',managerId:'$managerId',afterId:'$cursor'}) result;
    get items(){return (this.result.data?.rows||[]).map(row=>({...row,modality:row.modality?choice(row.modality):''}));}
    filter(event){if(validateContainer(event.currentTarget)){this.departmentId=event.detail.recordId||null;this.managerId=null;this.trail=[];this.cursors=[null];}}
    pickManager(event){if(!validateContainer(event.currentTarget))return;this.managerId=event.detail.recordId||null;this.trail=[];this.cursors=[null];}
    previous(){if(!this.firstPage)this.cursors=this.cursors.slice(0,-1);}next(){const id=this.result.data?.afterId;if(id&&id!==this.cursor)this.cursors=[...this.cursors,id];}
    up(){const last=this.trail[this.trail.length-1];this.managerId=last?.parent||null;this.cursors=last?.cursors||[null];this.trail=this.trail.slice(0,-1);}
    async create(event){if(!this.canManage)return;const unit=event.currentTarget.name==='department';const result=await openDialog(unit?labels.HR_ORG_BTN_DEPARTMENT:labels.HR_ORG_BTN_POSITION,{objectName:unit?department.objectApiName:position.objectApiName});if(result?.saved)await refreshApex(this.result);}
    get hasRows() { return Boolean(this.result.data?.rows.length); }
    openEmployee(event) {
        if(event.detail.action?.name==='team'){const row=event.detail.row;if(row.Id===this.managerId||this.trail.some(level=>level.parent===row.Id))return;this.trail=[...this.trail,{parent:this.managerId,label:row.fullName,cursors:this.cursors}];this.managerId=row.Id;this.cursors=[null];return;}
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.detail.row.Id, objectApiName: employee.objectApiName, actionName: 'view'
        } });
    }
}