import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import search from '@salesforce/apex/HR_DirectoryController.search';
import department from '@salesforce/schema/HR_Department__c';
import employee from '@salesforce/schema/HR_Employee__c';
import firstName from '@salesforce/schema/HR_Employee__c.HR_First_Name__c';
import lastName from '@salesforce/schema/HR_Employee__c.HR_Last_Name__c';
import title from '@salesforce/label/c.HR_EMP_HDR_DIRECTORY';
import first from '@salesforce/label/c.HR_EMP_LBL_FIRST_NAME';
import last from '@salesforce/label/c.HR_EMP_LBL_LAST_NAME';
import number from '@salesforce/label/c.HR_EMP_LBL_NUMBER';
import unit from '@salesforce/label/c.HR_EMP_LBL_DEPARTMENT';
import submit from '@salesforce/label/c.HR_EMP_BTN_SEARCH';
import empty from '@salesforce/label/c.HR_EMP_MSG_EMPTY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';
import error from '@salesforce/label/c.HR_EMP_ERR_DIRECTORY';

export default class HrEmployeeDirectory extends NavigationMixin(LightningElement) {
    labels = { title, last, unit, submit, empty, loading, error };
    departmentObject = department.objectApiName;
    columns = [
        { label: number, type: 'button', typeAttributes: { label: { fieldName: 'Name' }, variant: 'base' } },
        { label: first, fieldName: firstName.fieldApiName }, { label: last, fieldName: lastName.fieldApiName }
    ];
    draft = '';
    surname = '';
    departmentId = null;
    @wire(search, { surname: '$surname', departmentId: '$departmentId' }) result;

    get hasRows() { return Boolean(this.result.data?.length); }
    changeSurname(event) { this.draft = event.target.value; }
    changeDepartment(event) { this.departmentId = event.detail.recordId || null; }
    submitSearch(event) { event.preventDefault(); this.surname = this.draft.trim(); }
    openRecord(event) {
        this[NavigationMixin.Navigate]({ type: 'standard__recordPage', attributes: {
            recordId: event.detail.row.Id, objectApiName: employee.objectApiName, actionName: 'view'
        } });
    }
}