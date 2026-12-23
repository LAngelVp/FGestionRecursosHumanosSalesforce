import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import catalog from '@salesforce/apex/HR_TalentService.catalog';
import tracking from '@salesforce/apex/HR_TalentService.myLearning';
import workflow from '@salesforce/apex/HR_TalentService.workflow';
import enroll from '@salesforce/apex/HR_TalentService.enroll';
import advance from '@salesforce/apex/HR_TalentService.advance';
import roster from '@salesforce/apex/HR_TalentService.roster';
import grade from '@salesforce/apex/HR_TalentService.grade';
import suite from '@salesforce/label/c.HR_CAP_HDR_SUITE';
import publicCatalog from '@salesforce/label/c.HR_CAP_HDR_PUBLIC';
import admin from '@salesforce/label/c.HR_CAP_HDR_ADMIN';
import rosterTitle from '@salesforce/label/c.HR_CAP_HDR_ROSTER';
import members from '@salesforce/label/c.HR_CAP_BTN_ROSTER';
import gradeLabel from '@salesforce/label/c.HR_CAP_BTN_GRADE';
import running from '@salesforce/label/c.HR_CAP_LBL_RUNNING';
import capacity from '@salesforce/label/c.HR_CAP_LBL_CAPACITY';
import targetLabel from '@salesforce/label/c.HR_UX_LBL_ACTION_TARGET';
import closeLabel from '@salesforce/label/c.HR_GEN_BTN_CLOSE';
import manage from '@salesforce/customPermission/HR_Manage_Enterprise';
import course from '@salesforce/schema/HR_Training_Course__c';
import {labels,col,rowActions,action,openDialog,fieldNames,choice,controlProps,validateContainer} from 'c/hrEnterpriseUi';

export default class HrTrainingCatalog extends LightningElement {
    controls=controlProps;
    labels={...labels,suite,publicCatalog,admin,rosterTitle,members,gradeLabel,capacity}; canManage=Boolean(manage); text=''; busy=false; message='';courseId;@wire(roster,{courseId:'$courseId'}) attendees;
    closeLabel=closeLabel;focusRoster=false;opener;
    selectCourse(event){this.opener=event.currentTarget;this.courseId=this.opener.dataset.id;this.focusRoster=true;}
    renderedCallback(){if(this.focusRoster){const heading=this.template.querySelector('[data-roster-heading]');if(heading){this.focusRoster=false;heading.focus();}}}
    closeRoster(){this.courseId=undefined;this.focusRoster=false;const opener=this.opener;this.opener=null;if(opener?.isConnected)opener.focus();}
    rosterKey(event){if(event.key==='Escape'&&!event.defaultPrevented&&!event.isComposing){event.preventDefault();event.stopPropagation();this.closeRoster();}}
    context(action,name){return targetLabel.replace('{0}',()=>action).replace('{1}',()=>name);}
    async score(event){const id=event.currentTarget.dataset.id;const result=await openDialog(gradeLabel,{prompt:labels.HR_CAP_LBL_SCORE,promptType:'number',promptRequired:true,errorLabel:labels.HR_CAP_ERR_PROGRESS,command:(_,value)=>grade({courseId:this.courseId,enrollmentId:id,score:Number(value)})});if(result?.saved)await refreshApex(this.attendees);}
    get published(){const rules=this.config.data||{};return this.rows.filter(row=>[rules.CoursePublished,rules.CourseRunning].includes(row.HR_Status__c));}
    get catalogCards(){return this.published.map(row=>({...row,
        metaLine:[row.HR_Category__c,row.mode].map(value=>value?.trim()).filter(Boolean).join(' · '),
        hasHours:row.HR_Duration_Hours__c!=null,hasMetadata:Boolean(row.HR_Instructor__c||row.HR_Start_Date__c||row.HR_End_Date__c||row.HR_Duration_Hours__c!=null),
        fillStyle:`width: ${Math.max(0,Math.min(100,Number(row.fill)||0))}%` }));}
    get rosterRows(){return (this.attendees.data||[]).map(member=>({...member,hasScore:member.score!=null,gradeName:this.context(gradeLabel,member.name)}));}
    @wire(catalog,{text:'$text'}) courses;
    @wire(tracking) mine;
    @wire(workflow) config;
    columns=[col(labels.HR_CAP_LBL_COURSE,'courseName'),{label:labels.HR_VAC_LBL_STATUS,fieldName:'HR_Status__c',type:'hrStatus',typeAttributes:{badge:true,status:{fieldName:'HR_Status__c'}}},col(labels.HR_CAP_LBL_SCORE,'HR_Score__c','number'),col(labels.HR_VAC_LBL_END,'HR_Completion_Date__c','date-local'),rowActions((row,done)=>{
        const options=[];if(row.HR_Status__c===this.config.data?.TrainingEnrolled)options.push(action(labels.HR_CAP_BTN_START,'start'));if(row.HR_Status__c===this.config.data?.EnrollmentRunning)options.push(action(labels.HR_CAP_BTN_FINISH,'finish'));done(options);})];
    get rows(){const ids=new Set((this.mine.data||[]).map(r=>r.HR_Training_Course__c));const states=this.config.data||{};return (this.courses.data||[]).map(row=>({...row,mode:row.HR_Modality__c?choice(row.HR_Modality__c):'',joinName:this.context(labels.HR_CAP_BTN_ENROLL,row.Name),editName:this.context(labels.HR_GEN_BTN_EDIT,row.Name),rosterName:this.context(members,row.Name),
        publication:row.HR_Status__c===states.CourseRunning?running:row.HR_Status__c,available:row.HR_Max_Capacity__c==null?labels.HR_CAP_LBL_UNLIMITED:Math.max(0,row.HR_Max_Capacity__c-(row.HR_Enrollment_Count__c||0)),hasLimit:row.HR_Max_Capacity__c!=null,fill:row.HR_Max_Capacity__c?Math.min(100,100*(row.HR_Enrollment_Count__c||0)/row.HR_Max_Capacity__c):0,
        disabled:this.busy||!this.mine.data||ids.has(row.Id)||![states.CoursePublished,states.CourseRunning].includes(row.HR_Status__c)||(row.HR_Max_Capacity__c!=null && (row.HR_Enrollment_Count__c||0)>=row.HR_Max_Capacity__c)}));}
    get memberships(){return this.mine.data||[];}
    get hasCourses(){return Boolean(this.published.length);}
    search(event){if(validateContainer(event.currentTarget))this.text=event.target.value;}
    async reload(){await Promise.all([refreshApex(this.courses),refreshApex(this.mine)]);}
    async edit(event){const id=event.currentTarget.dataset.id;const result=await openDialog(id?labels.HR_GEN_BTN_EDIT:labels.HR_CAP_BTN_NEW,{objectName:course.objectApiName,recordId:id,fields:fieldNames('Name Category Description Objectives Modality Instructor Duration_Hours Start_Date End_Date Max_Capacity Status Is_Mandatory Provider')});if(result?.saved){this.message=labels.HR_GEN_MSG_SAVED;await this.reload();}}
    async join(event){if(this.busy)return;this.busy=true;try{await enroll({courseId:event.currentTarget.dataset.id});this.message=labels.HR_CAP_MSG_SAVED;await this.reload();}catch(e){this.message=e?.body?.message||labels.HR_CAP_ERR_ENROLL;}finally{this.busy=false;}}
    async progress(event){const {row,action:cmd}=event.detail;const finish=cmd.name==='finish';const result=await openDialog(cmd.label,{prompt:finish?labels.HR_CAP_LBL_SCORE:null,promptType:finish?'number':null,promptRequired:finish,errorLabel:labels.HR_CAP_ERR_PROGRESS,
        command:(_,score)=>advance({enrollmentId:row.Id,finish,score:finish&&score!==''?Number(score):null})});if(result?.saved){this.message=labels.HR_GEN_MSG_SAVED;await this.reload();}}
}