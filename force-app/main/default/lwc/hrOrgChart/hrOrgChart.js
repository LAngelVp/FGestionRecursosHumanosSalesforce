import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import chart from '@salesforce/apex/HR_DirectoryController.chart';
import employee from '@salesforce/schema/HR_Employee__c';
import first from '@salesforce/schema/HR_Employee__c.HR_First_Name__c';
import last from '@salesforce/schema/HR_Employee__c.HR_Last_Name__c';
import manager from '@salesforce/schema/HR_Employee__c.HR_Manager__c';
import title from '@salesforce/label/c.HR_ORG_HDR_CHART';
import windowLabel from '@salesforce/label/c.HR_ORG_MSG_WINDOW';
import error from '@salesforce/label/c.HR_EMP_ERR_DIRECTORY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';
import empty from '@salesforce/label/c.HR_EMP_MSG_EMPTY';
import { buildForest } from './tree';

export default class HrOrgChart extends NavigationMixin(LightningElement) {
    labels = { title, windowLabel, error, loading, empty };
    @wire(chart) result;
    get items() {
        return buildForest((this.result.data || []).map(row => ({ id: row.Id, manager: row[manager.fieldApiName],
            label: [row[first.fieldApiName], row[last.fieldApiName]].filter(Boolean).join(' ') || row.Name })));
    }
    get hasRows() { return Boolean(this.result.data?.length); }
    openEmployee(event) {
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.detail.name, objectApiName: employee.objectApiName, actionName: 'view'
        } });
    }
}