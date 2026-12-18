import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import courses from '@salesforce/apex/HR_TalentService.courses';
import myEnrollments from '@salesforce/apex/HR_TalentService.myEnrollments';
import enroll from '@salesforce/apex/HR_TalentService.enroll';
import duration from '@salesforce/schema/HR_Training_Course__c.HR_Duration_Hours__c';
import course from '@salesforce/schema/HR_Course_Enrollment__c.HR_Training_Course__c';
import stage from '@salesforce/schema/HR_Course_Enrollment__c.HR_Status__c';
import title from '@salesforce/label/c.HR_CAP_HDR_CATALOG';
import courseLabel from '@salesforce/label/c.HR_CAP_LBL_COURSE';
import hours from '@salesforce/label/c.HR_CAP_LBL_HOURS';
import join from '@salesforce/label/c.HR_CAP_BTN_ENROLL';
import saved from '@salesforce/label/c.HR_CAP_MSG_SAVED';
import error from '@salesforce/label/c.HR_CAP_ERR_ENROLL';
import empty from '@salesforce/label/c.HR_CAP_MSG_EMPTY';
import statusLabel from '@salesforce/label/c.HR_VAC_LBL_STATUS';
import loading from '@salesforce/label/c.HR_EMP_MSG_LOADING';

export default class HrTrainingCatalog extends LightningElement {
    labels = { title, empty, error, loading }; busy = false; message = '';
    columns = [{ label: courseLabel, fieldName: 'Name' }, { label: hours, fieldName: duration.fieldApiName, type: 'number' },
        { label: statusLabel, fieldName: 'enrollmentStatus' }, { type: 'button', typeAttributes: { label: join, disabled: { fieldName: 'disabled' } } }];
    @wire(courses) catalog;
    @wire(myEnrollments) memberships;
    get rows() {
        const statuses = new Map((this.memberships.data || []).map(row => [row[course.fieldApiName], row[stage.fieldApiName]]));
        return (this.catalog.data || []).map(row => ({ ...row, enrollmentStatus: statuses.get(row.Id), disabled: this.busy || !this.memberships.data || statuses.has(row.Id) }));
    }
    get hasRows() { return Boolean(this.catalog.data?.length); }
    async register(event) {
        if (this.busy) return; this.busy = true;
        try { await enroll({ courseId: event.detail.row.Id }); await refreshApex(this.memberships); this.message = saved; }
        catch { this.message = error; } finally { this.busy = false; }
    }
}