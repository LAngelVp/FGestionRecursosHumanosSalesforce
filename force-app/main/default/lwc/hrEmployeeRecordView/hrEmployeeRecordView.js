import { LightningElement, api, wire } from 'lwc';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import discipline from '@salesforce/schema/HR_Disciplinary_Action__c';
import moduleFlags from '@salesforce/apex/HR_PolicyService.moduleFlags';
export default class HrEmployeeRecordView extends LightningElement {
	@api recordId;@wire(moduleFlags) modules;@wire(getObjectInfo,{objectApiName:discipline}) legal;
	get showDiscipline(){return Boolean(this.legal?.data?.apiName);}
	get showAttendance(){return this.modules?.data?.attendance===true;}
	get showPayroll(){return this.modules?.data?.payroll===true;}
}
