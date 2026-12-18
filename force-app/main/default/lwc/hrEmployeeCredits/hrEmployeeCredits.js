import {LightningElement,api,wire} from 'lwc';
import credits from '@salesforce/apex/HR_CommercialPayroll.employeeCredits';
import {refreshApex} from '@salesforce/apex';
import {labels,openDialog,fieldNames} from 'c/hrEnterpriseUi';
import register from '@salesforce/label/c.HR_NOM_BTN_CREDIT';
import remaining from '@salesforce/label/c.HR_NOM_LBL_REMAINING';
export default class HrEmployeeCredits extends LightningElement{
    @api recordId;labels={...labels,register,remaining};@wire(credits,{employeeId:'$recordId'}) model;
    async edit(event){const id=event.currentTarget.dataset.id;const result=await openDialog(id?labels.HR_GEN_BTN_EDIT:register,{objectName:'HR_Recurring_Deduction__c',recordId:id,fields:fieldNames(id?'Name Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active':'Name Employee Type Calc_Mode Value Start_Date End_Date Remaining_Balance Is_Active'),defaults:id?{}:{HR_Employee__c:this.recordId},disabledFields:id?[]:['HR_Employee__c'],requiredFields:fieldNames('Name Type Calc_Mode Value Start_Date')});if(result?.saved)await refreshApex(this.model);}
}