import {LightningElement,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import matrix from '@salesforce/apex/HR_CommercialAttendance.matrix';
import decide from '@salesforce/apex/HR_CommercialAttendance.decide';
import {labels,attendanceTheme,validateContainer,controlProps} from 'c/hrEnterpriseUi';
import title from '@salesforce/label/c.HR_ASI_HDR_MATRIX';
import week from '@salesforce/label/c.HR_ASI_LBL_WEEK';
import half from '@salesforce/label/c.HR_ASI_LBL_HALF';
import justify from '@salesforce/label/c.HR_ASI_BTN_JUSTIFY';
import approve from '@salesforce/label/c.HR_ASI_BTN_EXTRA_YES';
import reject from '@salesforce/label/c.HR_ASI_BTN_EXTRA_NO';
import reason from '@salesforce/label/c.HR_ASI_LBL_REASON';
import missing from '@salesforce/label/c.HR_ASI_MSG_MISSING';
import extra from '@salesforce/label/c.HR_ASI_LBL_EXTRA';
import denied from '@salesforce/label/c.HR_ASI_ERR_DECIDE';
export default class HrAttendanceMatrix extends LightningElement{
    controls=controlProps;
    labels={...labels,title,justify,approve,reject,reason,missing,extra};first=null;fortnight=false;branch=null;department=null;selected;note='';busy=false;message='';mode='week';modes=[{label:week,value:'week'},{label:half,value:'half'}];
    @wire(matrix,{first:'$first',fortnight:'$fortnight',branch:'$branch',department:'$department'}) state;
    change(event){if(!validateContainer(event.currentTarget))return;const key=event.target.name;if(key==='mode'){this.mode=event.detail.value;this.fortnight=this.mode==='half';}else if(key==='first')this.first=event.target.value||null;else this[key]=event.detail.recordId||null;this.selected=null;}
    get grid(){const data=this.state.data;if(!data)return [];const byKey=new Map(data.marks.map(mark=>[mark.HR_Employee__c+mark.HR_Date__c,mark]));return data.people.map(person=>({id:person.Id,name:[person.HR_First_Name__c,person.HR_Last_Name__c].filter(Boolean).join(' '),cells:data.dates.map(date=>{const mark=byKey.get(person.Id+date);return {date,id:mark?.Id,disabled:!mark,label:(mark?.HR_Status__c||missing).replaceAll('_',' '),style:'slds-button slds-badge '+attendanceTheme(data.colors,mark?.HR_Status__c),extra:mark?.HR_Overtime_Hours__c||null};})}));}
    pick(event){this.selected=this.state.data.marks.find(mark=>mark.Id===event.currentTarget.dataset.id);this.note='';this.message='';}comment(event){this.note=event.target.value;}
    get canJustify(){const t=this.state.data?.colors||{};return [t.absent,t.missing,t.late].includes(this.selected?.HR_Status__c);}get canOvertime(){return this.selected?.HR_Overtime_Status__c===this.state.data?.pending;}get disabled(){return this.busy||!this.note.trim();}
    async save(event){if(this.busy||!this.selected||!validateContainer(this.template,{onError:value=>{this.message=value;}}))return;this.busy=true;const cmd=event.currentTarget.name;try{await decide({markId:this.selected.Id,note:this.note,approveOvertime:cmd==='justify'?null:cmd==='yes'});await refreshApex(this.state);this.selected=null;this.message=labels.HR_GEN_MSG_SAVED;}catch(failure){this.message=failure?.body?.message||denied;}finally{this.busy=false;}}
}