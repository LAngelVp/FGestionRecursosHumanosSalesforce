import { LightningElement,wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import history from '@salesforce/apex/HR_AttendanceService.history';
import identity from '@salesforce/apex/HR_Operations.identity';
import employee from '@salesforce/schema/HR_Employee__c';
import shift from '@salesforce/schema/HR_Employee__c.HR_Shift__c';
import {labels,col} from 'c/hrEnterpriseUi';
import checkIn from '@salesforce/apex/HR_AttendanceService.checkIn';
import checkOut from '@salesforce/apex/HR_AttendanceService.checkOut';
import title from '@salesforce/label/c.HR_ASI_HDR_CLOCK';
import enter from '@salesforce/label/c.HR_ASI_BTN_IN';
import leave from '@salesforce/label/c.HR_ASI_BTN_OUT';
import location from '@salesforce/label/c.HR_ASI_LBL_LOCATION';
import saved from '@salesforce/label/c.HR_ASI_MSG_SAVED';
import error from '@salesforce/label/c.HR_ASI_ERR_MARK';

export default class HrAttendanceClock extends LightningElement {
    labels = { ...labels,title, enter, leave, location };employee=employee;shiftFields=[shift];now=Date.now();timer;
    @wire(identity) person;@wire(history) marks;
    columns=[col(labels.HR_ASI_LBL_IN,'HR_Check_In__c','date'),col(labels.HR_ASI_LBL_OUT,'HR_Check_Out__c','date'),col(labels.HR_ASI_LBL_HOURS,'HR_Worked_Hours__c','number'),col(labels.HR_VAC_LBL_STATUS,'HR_Status__c')].map(c=>c.type==='date'?{...c,typeAttributes:{year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}}:c);
    connectedCallback(){this.timer=setInterval(()=>{this.now=Date.now();},1000);}
    disconnectedCallback(){clearInterval(this.timer);}
    busy = false;
    useLocation = false;
    message = '';
    toggle(event) { this.useLocation = event.target.checked; }
    async mark(event) {
        if (this.busy) return;
        const entering = event.currentTarget.name === 'in';
        this.busy = true;
        this.message = '';
        try {
            if (entering) {
                const position = this.useLocation ? await new Promise((resolve, reject) => navigator.geolocation.getCurrentPosition(resolve, reject)) : null;
                await checkIn({ latitude: position?.coords.latitude ?? null, longitude: position?.coords.longitude ?? null });
            } else { await checkOut(); }
            this.message = saved;await refreshApex(this.marks);
        } catch { this.message = error; } finally { this.busy = false; }
    }
}