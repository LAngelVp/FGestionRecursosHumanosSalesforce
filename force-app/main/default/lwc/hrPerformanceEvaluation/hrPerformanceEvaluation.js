import { LightningElement,wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { getObjectInfo,getPicklistValues } from 'lightning/uiObjectInfoApi';
import reviews from '@salesforce/apex/HR_TalentService.reviews';
import goals from '@salesforce/apex/HR_TalentService.reviewGoals';
import saveReview from '@salesforce/apex/HR_TalentService.saveReview';
import workflow from '@salesforce/apex/HR_TalentService.workflow';
import reviewObject from '@salesforce/schema/HR_Performance_Review__c';
import statusField from '@salesforce/schema/HR_Performance_Review__c.HR_Status__c';
import canReview from '@salesforce/customPermission/HR_Review_Performance';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import actor from '@salesforce/user/Id';
import {labels,col,action,rowActions,openDialog,fieldNames,controlProps,validateContainer} from 'c/hrEnterpriseUi';

export default class HrPerformanceEvaluation extends LightningElement {
    controls=controlProps;
    labels=labels; canReview=Boolean(canReview); cycle=''; status=''; message='';
    @wire(getObjectInfo,{objectApiName:reviewObject}) info;
    @wire(getPicklistValues,{recordTypeId:'$info.data.defaultRecordTypeId',fieldApiName:statusField}) stages;
    @wire(reviews,{cycle:'$cycle',status:'$status'}) list;
    @wire(workflow) config;
    get options(){return [{label:labels.HR_GEN_LBL_ALL,value:''},...(this.stages.data?.values||[])];}
    columns=[col(labels.HR_EMP_LBL_NUMBER,'Name'),col(labels.HR_DES_LBL_CYCLE,'HR_Cycle_Name__c'),col(labels.HR_DES_LBL_SCORE,'HR_Overall_Score__c','number'),col(labels.HR_VAC_LBL_STATUS,'HR_Status__c'),rowActions((row,done)=>{
        const items=[action(labels.HR_GEN_BTN_DETAIL,'view')];if(this.canReview && row.HR_Status__c===this.config.data?.ReviewDraft && (admin||actor===row.HR_Reviewer__c))items.push(action(labels.HR_GEN_BTN_EDIT,'edit'),action(labels.HR_DES_BTN_COMPLETE,'complete'));done(items);})];
    filterCycle(event){if(validateContainer(event.currentTarget))this.cycle=event.target.value;}
    filterStatus(event){if(validateContainer(event.currentTarget))this.status=event.detail.value;}
    create(){return this.form('new');}
    rowAction(event){return this.form(event.detail.action.name,event.detail.row.Id);}
    async form(mode,id){
        try{
            if(mode==='view'){await openDialog(labels.HR_GEN_BTN_DETAIL,{objectName:reviewObject.objectApiName,recordId:id,readonly:true});return;}
            const heading=mode==='new'?labels.HR_DES_BTN_NEW:mode==='complete'?labels.HR_DES_BTN_COMPLETE:labels.HR_GEN_BTN_EDIT;
            const initial=id?(await goals({recordId:id})).join('\n'):'';
            const result=await openDialog(heading,{objectName:reviewObject.objectApiName,recordId:id,
                fields:fieldNames('Employee Cycle_Name Review_Type Period_Start Period_End Self_Score Manager_Score Overall_Score Strengths Areas_Improvement Action_Plan'),
                requiredFields:fieldNames(mode==='complete'?'Employee Cycle_Name Review_Type Overall_Score':'Employee Cycle_Name Review_Type'),disabledFields:id?fieldNames('Employee'):[],prompt:labels.HR_DES_LBL_GOALS,promptMax:8192,initialPrompt:initial,errorLabel:labels.HR_DES_ERR_REVIEW,
                command:(values,answer)=>saveReview({input:{...values,sobjectType:reviewObject.objectApiName,Id:id||null},goals:String(answer||'').split(/\r?\n/).map(x=>x.trim()).filter(Boolean),complete:mode==='complete'})});
            if(result?.saved){this.message=labels.HR_DES_MSG_SAVED;await refreshApex(this.list);}
        }catch{this.message=labels.HR_DES_ERR_REVIEW;}
    }
}