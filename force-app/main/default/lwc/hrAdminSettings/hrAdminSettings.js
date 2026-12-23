import { LightningElement } from 'lwc';
import load from '@salesforce/apex/HR_PolicyService.loadCommercial';
import flags from '@salesforce/apex/HR_PolicyService.moduleFlags';
import savePolicy from '@salesforce/apex/HR_PolicyService.savePolicy';
import hasVerifiedSender from '@salesforce/apex/HR_PolicyService.hasVerifiedSender';
import verifiedSender from '@salesforce/label/c.HR_ORG_LBL_VERIFIED_SENDER';
import defaultSender from '@salesforce/label/c.HR_ORG_LBL_DEFAULT_SENDER';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import title from '@salesforce/label/c.HR_ORG_HDR_POLICY';
import saved from '@salesforce/label/c.HR_ORG_MSG_POLICY';
import invalid from '@salesforce/label/c.HR_ORG_ERR_POLICY';
import save from '@salesforce/label/c.HR_GEN_BTN_SAVE';
import closeNow from '@salesforce/apex/HR_AttendanceCloseBatch.closeNow';
import closeDay from '@salesforce/label/c.HR_ASI_BTN_CLOSE_DAY';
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
import {openDialog,fieldNames,labels as common,core,controlProps,validateContainer,describeInputs,readInputs} from 'c/hrEnterpriseUi';
import attendanceAccess from '@salesforce/customPermission/HR_Use_Attendance_Module';
import payrollAccess from '@salesforce/customPermission/HR_Use_Payroll_Module';
import {refreshApex} from '@salesforce/apex';
import expiry from '@salesforce/apex/HR_ContractExpiryBatch.launch';
import expiryLabel from '@salesforce/label/c.HR_EMP_BTN_EXPIRY';
import devicesLabel from '@salesforce/label/c.HR_ASI_HDR_DEVICES';
import startup from '@salesforce/label/c.HR_ORG_HDR_STARTUP';
import roles from '@salesforce/label/c.HR_ORG_HDR_ROLES';
import catalogs from '@salesforce/label/c.HR_ORG_HDR_CATALOGS';
import manage from '@salesforce/customPermission/HR_Manage_Enterprise';
import importTitle from '@salesforce/label/c.HR_ORG_HDR_IMPORT';

export default class HrAdminSettings extends LightningElement {
    labels={title,save,closeDay,mailSchedule,mailProcess,holidayTitle,newHoliday,expiryLabel,devicesLabel,startup,roles,catalogs,...common,...core}; object=policy; country;primary;record;busy=false;error='';
    refreshHealth(){return this.template.querySelector('c-hr-control-center')?.refreshHealth();}
    initialized(){this.read(this.country);}
    @wire(calendar,{nation:'$country'}) holidays;
    @wire(hasVerifiedSender,{nation:'$country'}) senderStatus;
    get senderLabel(){return this.senderStatus?.data===true?verifiedSender:this.senderStatus?.data===false?defaultSender:'';}
    get senderError(){return this.senderStatus?.error?invalid:'';}
    async holiday(event){const id=event.currentTarget.dataset.id;const result=await openDialog(id?common.HR_GEN_BTN_EDIT:newHoliday,{objectName:'HR_Holiday__c',recordId:id,fields:fieldNames('Name Date Country_Code Branch Is_Active'),defaults:id?{}:{HR_Country_Code__c:this.country},requiredFields:fieldNames('Name Date Country_Code')});if(result?.saved)await refreshApex(this.holidays);}
    async close(event){if(this.busy)return;this.busy=true;try{await ({close:closeNow,mailSchedule:scheduleMail,mailProcess:processMail,expiry}[event.target.name])();this.dispatchEvent(new ShowToastEvent({title:scheduled,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
    @wire(getObjectInfo,{objectApiName:policy}) info;
    get countryLabel(){return this.info.data?.fields.HR_Country__c.label;}
    get attendance(){return Boolean(attendanceAccess&&this.baseAttendance);}get payroll(){return Boolean(payrollAccess&&this.basePayroll);}
    baseAttendance=false;basePayroll=false;
    controls=controlProps;
    @wire(flags) moduleState;
    get sections(){const groups=[['brand',core.HDR_BRAND,'Company_Legal_Name Company_Tax_ID Employer_Registration Company_Address Sender_Email'],['roles',roles],['rules',core.HDR_RULES],['holidays',holidayTitle],['approvals',core.HDR_APPROVAL,'Department_Stage HR_Stage HR_User Director_Stage Director_User Expiry_Days Notify_Internal Notify_Email'],['modules',core.HDR_MODULES,[...(this.country===this.primary?['Enable_Attendance_Module','Enable_Payroll_Module']:[]),...(this.attendance?['Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes','Geo_Enabled','Max_Pin_Failures','Tardies_Per_Absence']:[]),...(this.payroll?['Overtime_Factor','Absence_Penalty_Type','Absence_Penalty_Value']:[])].join(' ')]];
        if(manage)groups.push(['bulk',importTitle]);return groups.map(([key,label,fields])=>{
            const editable=Boolean(fields&&this.record&&this.info.data),settings=key==='modules'||key==='approvals';
            const inputs=fields?describeInputs(fieldNames(fields),this.info.data?.fields,this.record||{},[],Boolean(this.record?.Id),this.country):[];
            return {key,label,[key]:true,editable,policyForm:editable||key==='approvals'||(key==='modules'&&(this.attendance||this.payroll)),gridClass:settings?'hr-settings-grid':'hr-form-grid',
                fields:inputs.map(field=>({...field,cellClass:this.info.data.fields[field.name]?.dataType==='Boolean'?'hr-setting-card':'hr-setting-field'}))};
        });}
    connectedCallback(){this.read('');}
    rememberModules(){if(this.country===this.primary){this.baseAttendance=this.record?.HR_Enable_Attendance_Module__c===true;this.basePayroll=this.record?.HR_Enable_Payroll_Module__c===true;}}
    async read(nation){this.busy=true;this.error='';try{this.record=await load({nation});this.country=this.record.HR_Country__c;if(!this.primary)this.primary=this.country;this.rememberModules();}catch(failure){this.error=failure?.body?.message||invalid;this.record=null;}finally{this.busy=false;}}
    switchCountry(event){if(!validateContainer(event.currentTarget))return;const nation=event.target.value.trim();if(nation!==this.country)this.read(nation);}
    async submit(event){event.preventDefault();if(this.busy)return;this.error='';const form=event.currentTarget,values=readInputs(form,event.detail.fields);if(!validateContainer(this.template.querySelector('[data-rule="country"]'))||!validateContainer(form,{metadata:this.info.data.fields,values,country:this.country,onError:message=>{this.error=message;}}))return;this.busy=true;try{const id=await savePolicy({nation:this.country,values});this.record={...this.record,...values,Id:id};this.rememberModules();if('HR_Enable_Attendance_Module__c' in values||'HR_Enable_Payroll_Module__c' in values)await refreshApex(this.moduleState);if('HR_Sender_Email__c' in values)await refreshApex(this.senderStatus);this.dispatchEvent(new ShowToastEvent({title:saved,variant:'success'}));}catch(failure){this.error=failure?.body?.message||invalid;}finally{this.busy=false;}}
}