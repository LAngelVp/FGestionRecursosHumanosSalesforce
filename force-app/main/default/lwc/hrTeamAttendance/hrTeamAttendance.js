import {LightningElement,api,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import dashboard from '@salesforce/apex/HR_TeamOperations.commercialDashboard';
import sendLeave from '@salesforce/apex/HR_TeamOperations.sendLeave';
import receipt from '@salesforce/apex/HR_TeamOperations.requestReceipt';
import {ShowToastEvent} from 'lightning/platformShowToastEvent';
import {labels} from 'c/hrEnterpriseUi';
import missing from '@salesforce/label/c.HR_ASI_MSG_MISSING';
import excess from '@salesforce/label/c.HR_ASI_LBL_EXCESS';
import lunchOut from '@salesforce/label/c.HR_ASI_LBL_LUNCH_OUT';
import lunchIn from '@salesforce/label/c.HR_ASI_LBL_LUNCH_IN';
import month from '@salesforce/label/c.HR_ASI_HDR_MONTH';
import tardies from '@salesforce/label/c.HR_ASI_HDR_TARDIES';
import last from '@salesforce/label/c.HR_NOM_HDR_LAST';
import sendLabel from '@salesforce/label/c.HR_VAC_BTN_EMAIL';
import receiptLabel from '@salesforce/label/c.HR_EMP_BTN_SEND_RECEIPT';
import sent from '@salesforce/label/c.HR_EMP_MSG_MAIL';
import queued from '@salesforce/label/c.HR_NOM_MSG_QUEUED';
import error from '@salesforce/label/c.HR_EMP_ERR_MAIL';
import day from '@salesforce/label/c.HR_ASI_LBL_DAY';
import net from '@salesforce/label/c.HR_ASI_LBL_NET';
import monthLabel from '@salesforce/label/c.HR_ASI_LBL_MONTH';
export default class HrTeamAttendance extends LightningElement {
    @api employeeId=null;@api section='all'; period=null;busy=false;labels={...labels,missing,excess,lunchOut,lunchIn,month,tardies,last,sendLabel,receiptLabel,day,net,monthLabel};
    @wire(dashboard,{employeeId:'$employeeId',monthStart:'$period'}) state;
    @api refresh(){return refreshApex(this.state);}
    get summary(){return this.section==='summary'||this.section==='all';}get table(){return this.state.data?.attendance&&(this.section==='marks'||this.section==='all');}get leaves(){return this.section==='leaves'||this.section==='all';}
    get metrics(){const data=this.state.data||{};return [[labels.HR_VAC_LBL_BALANCE,data.balance],...(data.attendance?[[month,data.days],[tardies,data.tardies]]:[]),...(data.payroll?[[last,data.lastReceipt]]:[])].map(([label,value])=>({label,value:value??'—'}));}
    get rows(){const data=this.state.data;if(!data)return [];const t=data.tokens,colors={[t.ontime]:'good',[t.tolerance]:'warning',[t.late]:'late',[t.absent]:'bad',[t.missing]:'bad',[t.vacation]:'info',[t.remote]:'info',[t.excused]:'info'};return data.marks.map(row=>({...row,style:'slds-badge '+(colors[row.HR_Status__c]||''),status:(row.HR_Status__c||missing).replaceAll('_',' '),marks:['HR_Check_In__c','HR_Lunch_Out__c','HR_Lunch_In__c','HR_Check_Out__c'].map(key=>({key,at:row[key]}))}));}
    get requests(){const data=this.state.data;return (data?.leaves||[]).map(row=>({...row,approved:row.HR_Status__c===data.approved,url:data.pdf+row.Id}));}
    changeMonth(event){this.period=event.target.value||null;}
    async deliver(event){if(this.busy)return;this.busy=true;const id=event.currentTarget.dataset.id;try{if(id)await sendLeave({requestId:id});else await receipt({employeeId:this.state.data.employee});this.dispatchEvent(new ShowToastEvent({title:id?sent:queued,variant:'success'}));await this.refresh();}catch(failure){this.dispatchEvent(new ShowToastEvent({title:failure?.body?.message||error,variant:'error'}));}finally{this.busy=false;}}
}