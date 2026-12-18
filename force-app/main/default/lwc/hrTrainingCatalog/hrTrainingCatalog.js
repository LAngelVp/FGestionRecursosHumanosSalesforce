import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import catalog from '@salesforce/apex/HR_TalentService.catalog';
import tracking from '@salesforce/apex/HR_TalentService.myLearning';
import workflow from '@salesforce/apex/HR_TalentService.workflow';
import enroll from '@salesforce/apex/HR_TalentService.enroll';
import advance from '@salesforce/apex/HR_TalentService.advance';
import manage from '@salesforce/customPermission/HR_Manage_Enterprise';
import course from '@salesforce/schema/HR_Training_Course__c';
import {labels,col,rowActions,action,openDialog,fieldNames,choice} from 'c/hrEnterpriseUi';

export default class HrTrainingCatalog extends LightningElement {
    labels=labels; canManage=Boolean(manage); text=''; busy=false; message='';
    @wire(catalog,{text:'$text'}) courses;
    @wire(tracking) mine;
    @wire(workflow) config;
    columns=[col(labels.HR_CAP_LBL_COURSE,'courseName'),col(labels.HR_VAC_LBL_STATUS,'HR_Status__c'),col(labels.HR_CAP_LBL_SCORE,'HR_Score__c','number'),col(labels.HR_VAC_LBL_END,'HR_Completion_Date__c','date-local'),rowActions((row,done)=>{
        const options=[];if(row.HR_Status__c===this.config.data?.TrainingEnrolled)options.push(action(labels.HR_CAP_BTN_START,'start'));if(row.HR_Status__c===this.config.data?.EnrollmentRunning)options.push(action(labels.HR_CAP_BTN_FINISH,'finish'));done(options);})];
    get rows(){const ids=new Set((this.mine.data||[]).map(r=>r.HR_Training_Course__c));const states=this.config.data||{};return (this.courses.data||[]).map(row=>({...row,mode:row.HR_Modality__c?choice(row.HR_Modality__c):'',
        seats:`${row.HR_Enrollment_Count__c??0} / ${row.HR_Max_Capacity__c??labels.HR_CAP_LBL_UNLIMITED}`,
        disabled:this.busy||!this.mine.data||ids.has(row.Id)||![states.CoursePublished,states.CourseRunning].includes(row.HR_Status__c)||(row.HR_Max_Capacity__c!=null && (row.HR_Enrollment_Count__c||0)>=row.HR_Max_Capacity__c)}));}
    get memberships(){return this.mine.data||[];}
    get hasCourses(){return Boolean(this.rows.length);}
    search(event){this.text=event.target.value;}
    async reload(){await Promise.all([refreshApex(this.courses),refreshApex(this.mine)]);}
    async edit(event){const id=event.currentTarget.dataset.id;const result=await openDialog(id?labels.HR_GEN_BTN_EDIT:labels.HR_CAP_BTN_NEW,{objectName:course.objectApiName,recordId:id,fields:fieldNames('Name Category Description Objectives Modality Instructor Duration_Hours Start_Date End_Date Max_Capacity Status Is_Mandatory Provider')});if(result?.saved){this.message=labels.HR_GEN_MSG_SAVED;await this.reload();}}
    async join(event){if(this.busy)return;this.busy=true;try{await enroll({courseId:event.currentTarget.dataset.id});this.message=labels.HR_CAP_MSG_SAVED;await this.reload();}catch(e){this.message=e?.body?.message||labels.HR_CAP_ERR_ENROLL;}finally{this.busy=false;}}
    async progress(event){const {row,action:cmd}=event.detail;const finish=cmd.name==='finish';const result=await openDialog(cmd.label,{prompt:finish?labels.HR_CAP_LBL_SCORE:null,promptType:finish?'number':null,errorLabel:labels.HR_CAP_ERR_PROGRESS,
        command:(_,score)=>advance({enrollmentId:row.Id,finish,score:finish&&score!==''?Number(score):null})});if(result?.saved){this.message=labels.HR_GEN_MSG_SAVED;await this.reload();}}
}