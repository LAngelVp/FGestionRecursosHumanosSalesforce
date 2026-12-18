import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { RefreshEvent } from 'lightning/refresh';
import contract from '@salesforce/schema/HR_Contract__c';
import title from '@salesforce/label/c.HR_EMP_HDR_DOCUMENTS';
import upload from '@salesforce/label/c.HR_EMP_LBL_UPLOAD';
import files from '@salesforce/label/c.HR_EMP_BTN_FILES';

export default class HrEmployeeDocuments extends NavigationMixin(LightningElement) {
    @api recordId;
    contractObject = contract.objectApiName;
    labels = { title, upload, files };
    refreshFiles() { this.dispatchEvent(new RefreshEvent()); }
    openFiles() {
        this[NavigationMixin.Navigate]({ type: 'standard__recordRelationshipPage', attributes: {
            recordId: this.recordId, objectApiName: contract.objectApiName,
            relationshipApiName: 'AttachedContentDocuments', actionName: 'view'
        } });
    }
}