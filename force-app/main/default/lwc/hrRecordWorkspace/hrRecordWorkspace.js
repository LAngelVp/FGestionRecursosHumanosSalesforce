import {LightningElement,api,wire} from 'lwc';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import {getRecord,notifyRecordUpdateAvailable} from 'lightning/uiRecordApi';
import {NavigationMixin} from 'lightning/navigation';
import {ShowToastEvent} from 'lightning/platformShowToastEvent';
import metrics from '@salesforce/apex/HR_TeamOperations.metrics';
import latestContract from '@salesforce/apex/HR_TeamOperations.latestContract';
import salaries from '@salesforce/apex/HR_TeamOperations.salaries';
import receipt from '@salesforce/apex/HR_TeamOperations.requestReceipt';
import {labels,core,openDialog} from 'c/hrEnterpriseUi';
import details from '@salesforce/label/c.HR_ORG_LBL_DETAILS';
import staff from '@salesforce/label/c.HR_ORG_LBL_ACTIVE_STAFF';
import departments from '@salesforce/label/c.HR_ORG_LBL_DEPARTMENTS';
import jobs from '@salesforce/label/c.HR_ORG_LBL_POSITIONS';
import band from '@salesforce/label/c.HR_ORG_LBL_BAND';
import profile from '@salesforce/label/c.HR_EMP_HDR_PROFILE';
import history from '@salesforce/label/c.HR_EMP_HDR_HISTORY';
import viewContract from '@salesforce/label/c.HR_EMP_BTN_CONTRACT';
import send from '@salesforce/label/c.HR_EMP_BTN_SEND_RECEIPT';
import queued from '@salesforce/label/c.HR_NOM_MSG_QUEUED';
import lifecycle from '@salesforce/label/c.HR_ONB_HDR_LIFECYCLE';
import financeLabel from '@salesforce/label/c.HR_NOM_HDR_CREDITS';
import payrollAccess from '@salesforce/customPermission/HR_Run_Payroll';
import adminAccess from '@salesforce/customPermission/HR_Manage_Enterprise';
const config={Branch:['standard:location','Code Is_Active Geofence_Radius_Meters Geo_Location Timezone','Address City State Country Phone Manager'],Department:['standard:groups','Code Branch Manager','Annual_Budget Cost_Center Department_Type Description Is_Active Parent_Department'],Position:['standard:employee','Code Level Department Headcount_Budget','Min_Salary Max_Salary Requirements Description Employment_Type Work_Modality Is_Active'],Shift:['standard:operating_hours','Start_Time End_Time Tolerance_Minutes','Work_Days'],Employee:['standard:employee','Status Branch Shift Position','First_Name Last_Name Employee_Code Email Hire_Date Department Manager Work_Modality Current_Salary Payment_Frequency'],Contract:['standard:contract','Status Approval_Status Proposed_Salary Base_Salary','Employee Start_Date End_Date Contract_Type Notes Signed_Date']};
const names=text=>text.split(' ').map(value=>`HR_${value}__c`);
export default class HrRecordWorkspace extends NavigationMixin(LightningElement){
    @api recordId;@api kind;@api showPayroll=false;@api showAttendance=false;@api showDiscipline=false;editing=false;busy=false;labels={...labels,...core,details,staff,departments,jobs,band,profile,history,viewContract,send,lifecycle,financeLabel};get canSeeCredits(){return this.employee&&this.showPayroll&&Boolean(payrollAccess||adminAccess);}
    get definition(){return config[this.kind]||['standard:record','',''];}get object(){return this.kind?`HR_${this.kind}__c`:undefined;}get icon(){return this.definition[0];}get nameField(){return this.object?[this.object+'.Name']:undefined;}
    get optional(){return this.object?[...names(this.definition[1]),...names(this.definition[2])].map(field=>this.object+'.'+field):undefined;}
    @wire(getRecord,{recordId:'$recordId',fields:'$nameField',optionalFields:'$optional'}) record;@wire(getObjectInfo,{objectApiName:'$object'}) info;
    get metricId(){return this.employee||this.contract?undefined:this.recordId;}@wire(metrics,{recordId:'$metricId'}) counts;get employeeId(){return this.employee?this.recordId:undefined;}@wire(salaries,{employeeId:'$employeeId'}) timeline;
    get employee(){return this.kind==='Employee';}get contract(){return this.kind==='Contract';}get position(){return this.kind==='Position';}get shift(){return this.kind==='Shift';}
    get title(){return this.record.data?.fields.Name.value;}get caption(){return this.info.data?.label;}get relatedLabel(){return this.kind==='Branch'?departments:jobs;}get showRelated(){return this.kind==='Branch'||this.kind==='Department';}
    get visibleFields(){return [...names(this.definition[1]),...names(this.definition[2])].filter(name=>this.info.data?.fields[name]);}get editableFields(){return this.visibleFields.filter(name=>this.info.data.fields[name].updateable&&!['HR_Approval_Status__c','HR_Submitted_By__c'].includes(name));}get canEdit(){return this.info.data?.updateable&&this.editableFields.length;}
    get badges(){return names(this.definition[1]).filter(name=>this.record.data?.fields[name]&&this.info.data?.fields[name]).map(name=>{const field=this.record.data.fields[name];let value=field.displayValue??field.value;if(value&&typeof value==='object')value=[value.latitude,value.longitude].filter(v=>v!=null).join(', ');if(typeof value==='boolean')value=value?'✓':'−';return {name,label:this.info.data.fields[name].label,value:value??'—'};});}
    get workdays(){return (this.record.data?.fields.HR_Work_Days__c?.value||'').split(';').filter(Boolean).map(day=>({day,label:new Intl.DateTimeFormat(undefined,{weekday:'short',timeZone:'UTC'}).format(new Date(Date.UTC(2024,0,Number(day))))}));}
    get range(){const fields=this.record.data?.fields;const min=fields?.HR_Min_Salary__c?.value,max=fields?.HR_Max_Salary__c?.value;return min!=null&&max!=null?{min,max,portion:max>0?Math.round(min/max*100):0}:null;}
    async edit(){if(!this.canEdit||this.busy)return;this.busy=true;try{const result=await openDialog(labels.HR_GEN_BTN_EDIT,{objectName:this.object,recordId:this.recordId,fields:this.editableFields});if(result?.saved)await this.saved();}finally{this.busy=false;}}
    async saved(){await notifyRecordUpdateAvailable([{recordId:this.recordId}]);}
    async action(event){if(this.busy)return;this.busy=true;try{if(event.target.name==='contract'){const id=await latestContract({employeeId:this.recordId});if(!id)throw Error();this[NavigationMixin.Navigate]({type:'standard__recordPage',attributes:{recordId:id,actionName:'view'}});}else{await receipt({employeeId:this.recordId});this.dispatchEvent(new ShowToastEvent({title:queued,variant:'success'}));}}catch(failure){this.dispatchEvent(new ShowToastEvent({title:failure?.body?.message||labels.HR_APR_ERR_DECISION,variant:'error'}));}finally{this.busy=false;}}
}