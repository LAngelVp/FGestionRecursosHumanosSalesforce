import { LightningElement,wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import history from '@salesforce/apex/HR_AttendanceService.history';
import identity from '@salesforce/apex/HR_Operations.identity';
import requiresLocation from '@salesforce/apex/HR_AttendanceService.requiresLocation';
import employee from '@salesforce/schema/HR_Employee__c';
import shift from '@salesforce/schema/HR_Employee__c.HR_Shift__c';
import {labels,col,validateContainer} from 'c/hrEnterpriseUi';
import selfPunch from '@salesforce/apex/HR_AttendanceService.selfPunch';
import punch from '@salesforce/label/c.HR_ASI_BTN_PUNCH';
import title from '@salesforce/label/c.HR_ASI_HDR_CLOCK';
import enter from '@salesforce/label/c.HR_ASI_BTN_IN';
import leave from '@salesforce/label/c.HR_ASI_BTN_OUT';
import location from '@salesforce/label/c.HR_ASI_LBL_LOCATION';
import saved from '@salesforce/label/c.HR_ASI_MSG_SAVED';
import error from '@salesforce/label/c.HR_ASI_ERR_MARK';

export default class HrAttendanceClock extends LightningElement {
    labels = { ...labels,title, enter, leave, location,punch };employee=employee;shiftFields=[shift];now=Date.now();timer;
    @wire(identity) person;@wire(history) marks;
    @wire(requiresLocation) geo;
    columns=[col(labels.HR_ASI_LBL_IN,'HR_Check_In__c','date'),col(labels.HR_ASI_LBL_OUT,'HR_Check_Out__c','date'),col(labels.HR_ASI_LBL_HOURS,'HR_Worked_Hours__c','number'),col(labels.HR_VAC_LBL_STATUS,'HR_Status__c')].map(c=>c.type==='date'?{...c,typeAttributes:{year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}}:c);
    connectedCallback(){this.timer=setInterval(()=>{this.now=Date.now();},1000);}
    disconnectedCallback(){clearInterval(this.timer);}
    busy = false;
    useLocation = false;
    message = '';
    toggle(event) { this.useLocation = event.target.checked; }
    async mark(event) {
        if (this.busy || !validateContainer(this.template)) return;
        this.busy = true;
        this.message = '';
        try {
            const position = this.useLocation || this.geo.data ? await new Promise((resolve, reject) => navigator.geolocation.getCurrentPosition(resolve, reject)) : null;
            const result=await selfPunch({latitude:position?.coords.latitude??null,longitude:position?.coords.longitude??null});
            this.message = `${saved} ${result.event}`;await this.template.querySelector('c-hr-team-attendance')?.refresh();
        } catch (failure) { this.message = failure?.body?.message || (failure?.code?labels.HR_ASI_ERR_GEO:error); } finally { this.busy = false; }
    }
}