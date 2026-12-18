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
import calendar from '@salesforce/apex/HR_CommercialAttendance.calendar';
import holidayTitle from '@salesforce/label/c.HR_ASI_HDR_HOLIDAYS';
import newHoliday from '@salesforce/label/c.HR_ASI_BTN_HOLIDAY';
import {openDialog,fieldNames,labels as common} from 'c/hrEnterpriseUi';
import {refreshApex} from '@salesforce/apex';
import expiry from '@salesforce/apex/HR_ContractExpiryBatch.launch';
import scheduleExpiry from '@salesforce/apex/HR_ContractExpiryBatch.scheduleAlerts';
import expiryLabel from '@salesforce/label/c.HR_EMP_BTN_EXPIRY';
import scheduleExpiryLabel from '@salesforce/label/c.HR_EMP_BTN_SCHEDULE_EXPIRY';
import devicesLabel from '@salesforce/label/c.HR_ASI_HDR_DEVICES';

export default class HrAdminSettings extends LightningElement {
    labels={title,save,closeDay,schedule,mailSchedule,mailProcess,holidayTitle,newHoliday,expiryLabel,scheduleExpiryLabel,devicesLabel,...common}; object=policy; country=''; record; busy=false; error='';
    @wire(calendar,{nation:'$country'}) holidays;
    async holiday(event){const id=event.currentTarget.dataset.id;const result=await openDialog(id?common.HR_GEN_BTN_EDIT:newHoliday,{objectName:'HR_Holiday__c',recordId:id,fields:fieldNames('Name Date Country_Code Branch Is_Active'),defaults:id?{}:{HR_Country_Code__c:this.country},requiredFields:fieldNames('Name Date Country_Code')});if(result?.saved)await refreshApex(this.holidays);}
    async close(event){if(this.busy)return;this.busy=true;try{await ({schedule:scheduleDaily,close:closeNow,mailSchedule:scheduleMail,mailProcess:processMail,expiry,scheduleExpiry}[event.target.name])();this.dispatchEvent(new ShowToastEvent({title:scheduled,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
    @wire(getObjectInfo,{objectApiName:policy}) info;
    get countryLabel(){return this.info.data?.fields.HR_Country__c.label;}
    get fields(){return ['Company_Legal_Name','Company_Tax_ID','Employer_Registration','Company_Address','Expiry_Days','Overtime_Factor','Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes','Tardies_Per_Absence','Absence_Penalty_Type','Absence_Penalty_Value','Department_Stage','HR_Stage','HR_User','Director_Stage','Director_User','Notify_Internal','Notify_Email','Geo_Enabled','Max_Pin_Failures'].map(key=>{const name=`HR_${key}__c`;return {name,value:this.record?.[name]};});}
    connectedCallback(){this.read('');}
    async read(nation){this.busy=true;this.error='';try{this.record=await load({nation});this.country=this.record.HR_Country__c;}catch(failure){this.error=failure?.body?.message||invalid;this.record=null;}finally{this.busy=false;}}
    switchCountry(event){const nation=event.target.value?.trim().toUpperCase();if(nation!==this.country)this.read(nation);}
    async submit(event){event.preventDefault();if(this.busy)return;this.busy=true;this.error='';const values=event.detail.fields;try{const id=await savePolicy({nation:this.country,values});this.record={...this.record,...values,Id:id};this.dispatchEvent(new ShowToastEvent({title:saved,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
}