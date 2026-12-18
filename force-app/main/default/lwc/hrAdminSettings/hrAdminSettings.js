import { LightningElement } from 'lwc';
import load from '@salesforce/apex/HR_PolicyService.load';
import savePolicy from '@salesforce/apex/HR_PolicyService.savePolicy';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import title from '@salesforce/label/c.HR_ORG_HDR_POLICY';
import saved from '@salesforce/label/c.HR_ORG_MSG_POLICY';
import invalid from '@salesforce/label/c.HR_ORG_ERR_POLICY';
import save from '@salesforce/label/c.HR_GEN_BTN_SAVE';
import closeNow from '@salesforce/apex/HR_AttendanceCloseBatch.closeNow';
import scheduleDaily from '@salesforce/apex/HR_AttendanceCloseBatch.scheduleDaily';
import closeDay from '@salesforce/label/c.HR_ASI_BTN_CLOSE_DAY';
import schedule from '@salesforce/label/c.HR_ASI_BTN_SCHEDULE';
import scheduled from '@salesforce/label/c.HR_ASI_MSG_CLOSE';
import scheduleMail from '@salesforce/apex/HR_ReceiptDeliveryBatch.scheduleMail';
import processMail from '@salesforce/apex/HR_ReceiptDeliveryBatch.process';
import mailSchedule from '@salesforce/label/c.HR_NOM_BTN_SCHEDULE';
import mailProcess from '@salesforce/label/c.HR_NOM_BTN_PROCESS';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { wire } from 'lwc';
import policy from '@salesforce/schema/HR_Policy_Config__c';

export default class HrAdminSettings extends LightningElement {
    labels={title,save,closeDay,schedule,mailSchedule,mailProcess}; object=policy; country=''; record; busy=false; error='';
    async close(event){if(this.busy)return;this.busy=true;try{await ({schedule:scheduleDaily,close:closeNow,mailSchedule:scheduleMail,mailProcess:processMail}[event.target.name])();this.dispatchEvent(new ShowToastEvent({title:scheduled,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
    @wire(getObjectInfo,{objectApiName:policy}) info;
    get countryLabel(){return this.info.data?.fields.HR_Country__c.label;}
    get fields(){return ['Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes','Tardies_Per_Absence','Absence_Penalty_Type','Absence_Penalty_Value','Department_Stage','HR_Stage','HR_User','Director_Stage','Director_User','Notify_Internal','Notify_Email','Geo_Enabled','Max_Pin_Failures'].map(key=>{const name=`HR_${key}__c`;return {name,value:this.record?.[name]};});}
    connectedCallback(){this.read('');}
    async read(nation){this.busy=true;this.error='';try{this.record=await load({nation});this.country=this.record.HR_Country__c;}catch(failure){this.error=failure?.body?.message||invalid;this.record=null;}finally{this.busy=false;}}
    switchCountry(event){const nation=event.target.value?.trim().toUpperCase();if(nation!==this.country)this.read(nation);}
    async submit(event){event.preventDefault();if(this.busy)return;this.busy=true;this.error='';const values=event.detail.fields;try{const id=await savePolicy({nation:this.country,values});this.record={...this.record,...values,Id:id};this.dispatchEvent(new ShowToastEvent({title:saved,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
}