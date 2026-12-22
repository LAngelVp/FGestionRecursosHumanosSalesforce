import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import directory from '@salesforce/apex/HR_DirectoryController.directory';
import { refreshApex } from '@salesforce/apex';
import canManage from '@salesforce/customPermission/HR_Manage_Enterprise';
import department from '@salesforce/schema/HR_Department__c';
import position from '@salesforce/schema/HR_Position__c';
import {labels,orgColumns,fullNameColumn,photoColumn,col,openDialog,choice,validateContainer} from 'c/hrEnterpriseUi';
import employee from '@salesforce/schema/HR_Employee__c';
import title from '@salesforce/label/c.HR_ORG_HDR_CHART';
import windowLabel from '@salesforce/label/c.HR_ORG_MSG_WINDOW';
import error from '@salesforce/label/c.HR_EMP_ERR_DIRECTORY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';
import empty from '@salesforce/label/c.HR_EMP_MSG_EMPTY';
import { buildForest } from './tree';

export default class HrOrgChart extends NavigationMixin(LightningElement) {
    labels = { ...labels,title, windowLabel, error, loading, empty };departmentObject=department.objectApiName; canManage=Boolean(canManage);
    departmentId=null; columns=[fullNameColumn,photoColumn,...orgColumns,col(labels.HR_ORG_LBL_REPORTS,'reports','number')];
    @wire(directory,{text:'',departmentId:'$departmentId',positionId:null,status:'',hierarchy:true}) result;
    get items() {
        const convert = node => { const {items,...row}=node; if(items.length)row._children=items.map(convert);return row; };
        return buildForest((this.result.data || []).map(row=>({...row,id:row.Id,manager:row.managerId,modality:row.modality?choice(row.modality):'',label:row.fullName}))).map(convert);
    }
    filter(event){if(validateContainer(event.currentTarget))this.departmentId=event.detail.recordId||null;}
    toggle(event){const grid=this.template.querySelector('lightning-tree-grid');if(grid){if(event.currentTarget.name==='expand')grid.expandAll();else grid.collapseAll();}}
    async create(event){if(!this.canManage)return;const unit=event.currentTarget.name==='department';const result=await openDialog(unit?labels.HR_ORG_BTN_DEPARTMENT:labels.HR_ORG_BTN_POSITION,{objectName:unit?department.objectApiName:position.objectApiName});if(result?.saved)await refreshApex(this.result);}
    get hasRows() { return Boolean(this.result.data?.length); }
    openEmployee(event) {
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.detail.row.Id, objectApiName: employee.objectApiName, actionName: 'view'
        } });
    }
}