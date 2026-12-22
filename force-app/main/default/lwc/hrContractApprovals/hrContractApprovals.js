import {api,wire,LightningElement} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import {getRecord,notifyRecordUpdateAvailable} from 'lightning/uiRecordApi';
import approvalStatus from '@salesforce/schema/HR_Contract__c.HR_Approval_Status__c';
import {ShowToastEvent} from 'lightning/platformShowToastEvent';
import queue from '@salesforce/apex/HR_ContractApprovalService.queue';
import statuses from '@salesforce/apex/HR_ContractApprovalService.statuses';
import preview from '@salesforce/apex/HR_ContractApprovalService.preview';
import submit from '@salesforce/apex/HR_ContractApprovalService.submit';
import decide from '@salesforce/apex/HR_ContractApprovalService.decide';
import reassign from '@salesforce/apex/HR_ContractApprovalService.reassign';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import actor from '@salesforce/user/Id';
import {labels,validateContainer,rules,controlProps,inputProps} from 'c/hrEnterpriseUi';
import title from '@salesforce/label/c.HR_APR_HDR_CONTRACT';
import send from '@salesforce/label/c.HR_APR_BTN_SUBMIT';
import add from '@salesforce/label/c.HR_APR_BTN_ADD';
import remove from '@salesforce/label/c.HR_APR_BTN_REMOVE';
import assign from '@salesforce/label/c.HR_APR_BTN_REASSIGN';
import notes from '@salesforce/label/c.HR_APR_LBL_OBSERVATIONS';
import user from '@salesforce/label/c.HR_APR_LBL_USER';
import email from '@salesforce/label/c.HR_APR_LBL_EMAIL';
import salary from '@salesforce/label/c.HR_APR_LBL_PROPOSAL';
import alerts from '@salesforce/label/c.HR_APR_LBL_SENT';
import invalid from '@salesforce/label/c.HR_APR_ERR_CONTRACT';
import accept from '@salesforce/label/c.HR_APR_BTN_ACCEPT';
import reject from '@salesforce/label/c.HR_APR_BTN_REJECT';
import approverError from '@salesforce/label/c.HR_UX_ERR_APPROVER';
export default class HrContractApprovals extends LightningElement{
    get controls(){return {...controlProps,note:this.draft?inputProps({...rules.note,maxLength:1000}):controlProps.note};}
    @api recordId;labels={...labels,title,send,add,remove,assign,notes,user,email,salary,alerts,accept,reject};extra=[];sequence=0;note='';proposal;newUser;busy=false;error='';
    @wire(queue,{recordId:'$recordId'}) steps;@wire(statuses) tokens;@wire(getRecord,{recordId:'$recordId',fields:[approvalStatus]}) header;
    get current(){return this.header.data?.fields.HR_Approval_Status__c.value;}
    get preId(){return admin&&this.header.data&&this.tokens.data&&(!this.current||this.current===this.tokens.data.draft)&&this.steps.data&&!this.steps.data.length?this.recordId:undefined;}@wire(preview,{recordId:'$preId'}) required;
    get draft(){return this.preId;}get pending(){return this.current===this.tokens.data?.open?this.steps.data?.find(row=>row.HR_Status__c===this.tokens.data?.pending):null;}get myTurn(){return this.pending?.HR_Approver_User__c===actor;}
    get records(){return this.steps.data||[];}get defaultRows(){return (this.required.data||[]).map((row,index)=>({...row,key:String(index)}));}get allowReassign(){return admin&&this.pending;}get fault(){return this.error||this.steps.error?.body?.message||this.required.error?.body?.message;}
    input(event){const key=event.target.name;if(key==='salary')this.proposal=event.detail.value;if(key==='note')this.note=event.detail.value;if(key==='newUser')this.newUser=event.detail.recordId;}
    add(){this.extra=[...this.extra,{key:String(++this.sequence),userId:null,email:''}];}remove(event){this.extra=this.extra.filter(row=>row.key!==event.currentTarget.dataset.key);}editExtra(event){const key=event.currentTarget.dataset.key;this.extra=this.extra.map(row=>row.key!==key?row:{...row,[event.target.name]:event.target.name==='userId'?event.detail.recordId:event.detail.value});}
    async command(event){if(this.busy)return;this.error='';const action=event.currentTarget.name;
        const problemFor=control=>{const row=this.extra.find(item=>item.key===control.dataset?.key);return row&&Boolean(row.userId)===Boolean(row.email?.trim())?approverError:'';};
        const noteRule=action==='reject'?rules.reason:action==='submit'?{...rules.note,maxLength:1000}:rules.note;
        if(!validateContainer(this.template,{overrides:{note:noteRule,newUser:{required:action==='assign'}},problemFor,onError:message=>{this.error=message;}}))return;
        this.busy=true;try{if(action==='submit'){await submit({recordId:this.recordId,salary:Number(this.proposal),observations:this.note,additionalJson:JSON.stringify(this.extra.map(({userId,email:address})=>({userId,email:address||null})))});}else if(action==='assign'){await reassign({recordId:this.recordId,stepId:this.pending.Id,newUser:this.newUser,observations:this.note});}else{await decide({recordId:this.recordId,stepId:this.pending.Id,approve:action==='approve',observations:this.note});}this.extra=[];this.note='';this.newUser=null;await Promise.all([refreshApex(this.steps),notifyRecordUpdateAvailable([{recordId:this.recordId}])]);this.dispatchEvent(new CustomEvent('decision'));this.dispatchEvent(new ShowToastEvent({title:labels.HR_GEN_MSG_SAVED,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
}