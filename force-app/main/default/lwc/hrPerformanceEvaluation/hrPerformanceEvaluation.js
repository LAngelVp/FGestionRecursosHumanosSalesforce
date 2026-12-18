import { LightningElement } from 'lwc';
import review from '@salesforce/apex/HR_TalentService.review';
import objectName from '@salesforce/schema/HR_Performance_Review__c';
import employee from '@salesforce/schema/HR_Performance_Review__c.HR_Employee__c';
import cycle from '@salesforce/schema/HR_Performance_Review__c.HR_Cycle_Name__c';
import type from '@salesforce/schema/HR_Performance_Review__c.HR_Review_Type__c';
import score from '@salesforce/schema/HR_Performance_Review__c.HR_Overall_Score__c';
import title from '@salesforce/label/c.HR_DES_HDR_REVIEW';
import save from '@salesforce/label/c.HR_DES_BTN_SAVE';
import goalLabel from '@salesforce/label/c.HR_DES_LBL_GOALS';
import saved from '@salesforce/label/c.HR_DES_MSG_SAVED';
import error from '@salesforce/label/c.HR_DES_ERR_REVIEW';

export default class HrPerformanceEvaluation extends LightningElement {
    labels = { title, save, goalLabel }; fields = { employee, cycle, type, score }; objectName = objectName;
    goals = ''; message = ''; busy = false;
    changeGoals(event) { this.goals = event.target.value; }
    async submit(event) {
        event.preventDefault(); if (this.busy) return;
        const values = event.detail.fields;
        const goals = this.goals.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
        if (!goals.length) { this.message = error; return; }
        this.busy = true;
        try {
            await review({ employeeId: values[employee.fieldApiName], cycle: values[cycle.fieldApiName],
                reviewType: values[type.fieldApiName], score: values[score.fieldApiName], goals });
            this.message = saved; this.goals = '';
            this.template.querySelectorAll('lightning-input-field').forEach(input => input.reset());
        } catch { this.message = error; } finally { this.busy = false; }
    }
}