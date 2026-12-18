import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import identity from '@salesforce/apex/HR_Operations.identity';
import available from '@salesforce/apex/HR_VacationService.available';
import mine from '@salesforce/apex/HR_VacationService.mine';
import inbox from '@salesforce/apex/HR_VacationService.inbox';
import request from '@salesforce/apex/HR_VacationService.request';
import decide from '@salesforce/apex/HR_VacationService.decide';
import leaveObject from '@salesforce/schema/HR_Leave_Request__c';
import kind from '@salesforce/schema/HR_Leave_Request__c.HR_Leave_Type__c';
import start from '@salesforce/schema/HR_Leave_Request__c.HR_Start_Date__c';
import end from '@salesforce/schema/HR_Leave_Request__c.HR_End_Date__c';
import comments from '@salesforce/schema/HR_Leave_Request__c.HR_Comments__c';
import stage from '@salesforce/schema/HR_Leave_Request__c.HR_Status__c';
import staff from '@salesforce/schema/HR_Employee__c';
import first from '@salesforce/schema/HR_Employee__c.HR_First_Name__c';
import last from '@salesforce/schema/HR_Employee__c.HR_Last_Name__c';
import title from '@salesforce/label/c.HR_EMP_HDR_SELF';
import self from '@salesforce/label/c.HR_EMP_LBL_SELF';
import attendance from '@salesforce/label/c.HR_ASI_HDR_CLOCK';
import vacation from '@salesforce/label/c.HR_VAC_HDR_MINE';
import team from '@salesforce/label/c.HR_APR_HDR_TEAM';
import balance from '@salesforce/label/c.HR_VAC_LBL_BALANCE';
import startLabel from '@salesforce/label/c.HR_VAC_LBL_START';
import endLabel from '@salesforce/label/c.HR_VAC_LBL_END';
import statusLabel from '@salesforce/label/c.HR_VAC_LBL_STATUS';
import submit from '@salesforce/label/c.HR_VAC_BTN_REQUEST';
import accept from '@salesforce/label/c.HR_APR_BTN_ACCEPT';
import reject from '@salesforce/label/c.HR_APR_BTN_REJECT';
import empty from '@salesforce/label/c.HR_VAC_MSG_EMPTY';
import saved from '@salesforce/label/c.HR_VAC_MSG_SAVED';
import invalid from '@salesforce/label/c.HR_VAC_ERR_BALANCE';
import denied from '@salesforce/label/c.HR_APR_ERR_DECISION';
import noIdentity from '@salesforce/label/c.HR_GEN_ERR_IDENTITY';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';

export default class HrSelfServicePortal extends LightningElement {
    labels = { title, self, attendance, vacation, team, balance, submit, empty, denied, noIdentity, loading };
    fields = { kind, start, end, comments };
    employeeObject = staff; employeeFields = [first, last]; leaveObject = leaveObject;
    columns = [{ label: startLabel, fieldName: start.fieldApiName, type: 'date-local' },
        { label: endLabel, fieldName: end.fieldApiName, type: 'date-local' }, { label: statusLabel, fieldName: stage.fieldApiName }];
    teamColumns = [...this.columns, { type: 'action', typeAttributes: { rowActions: [{ label: accept, name: 'accept' }, { label: reject, name: 'reject' }] } }];
    busy = false; message = '';
    @wire(identity) person;
    @wire(available) credit;
    @wire(mine) requests;
    @wire(inbox) pending;
    get hasCredit() { return this.credit.data !== undefined; }
    get hasMine() { return Boolean(this.requests.data?.length); }
    get hasTeam() { return Boolean(this.pending.data?.length); }
    async save(operation, fallback) {
        if (this.busy) return;
        this.busy = true; this.message = '';
        try {
            await operation(); this.message = saved;
            await Promise.all([this.credit, this.requests, this.pending].map(result => refreshApex(result)));
        } catch { this.message = fallback; } finally { this.busy = false; }
    }
    submit(event) {
        event.preventDefault(); const data = event.detail.fields;
        return this.save(() => request({ startDate: data[start.fieldApiName], endDate: data[end.fieldApiName],
            leaveType: data[kind.fieldApiName], comments: data[comments.fieldApiName] || null }), invalid);
    }
    resolve(event) {
        const { action, row } = event.detail;
        return this.save(() => decide({ requestId: row.Id, approve: action.name === 'accept' }), denied);
    }
}