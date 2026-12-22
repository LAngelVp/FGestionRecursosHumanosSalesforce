import {LightningElement,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import devices from '@salesforce/apex/HR_KioskDevices.devices';
import enroll from '@salesforce/apex/HR_KioskDevices.enroll';
import setActive from '@salesforce/apex/HR_KioskDevices.setActive';
import {labels,validateContainer,controlProps} from 'c/hrEnterpriseUi';
import title from '@salesforce/label/c.HR_ASI_HDR_DEVICES';
import register from '@salesforce/label/c.HR_ASI_BTN_DEVICE';
import revoke from '@salesforce/label/c.HR_ASI_BTN_REVOKE';
import enable from '@salesforce/label/c.HR_ASI_BTN_ENABLE';
import nameLabel from '@salesforce/label/c.HR_ASI_LBL_TABLET';
import once from '@salesforce/label/c.HR_ASI_MSG_ONCE';
import copy from '@salesforce/label/c.HR_ASI_BTN_COPY';
import seen from '@salesforce/label/c.HR_ASI_LBL_LAST_SEEN';
import error from '@salesforce/label/c.HR_ASI_ERR_DEVICE';
export default class HrDeviceAdmin extends LightningElement{
    controls=controlProps;
    labels={...labels,title,register,revoke,enable,nameLabel,once,copy,seen};name='';branchId;token='';busy=false;message='';@wire(devices) records;
    get rows(){return (this.records.data||[]).map(row=>({...row,action:row.HR_Is_Active__c?revoke:enable}));}get disabled(){return this.busy||!this.name.trim()||!this.branchId;}
    change(event){if(event.target.name==='name')this.name=event.target.value;else this.branchId=event.detail.recordId;}
    async create(){if(this.busy||!validateContainer(this.template,{onError:value=>{this.message=value;}})||this.disabled)return;this.busy=true;this.token='';try{this.token=await enroll({name:this.name,branchId:this.branchId});this.name='';this.message='';await refreshApex(this.records);}catch(failure){this.message=failure?.body?.message||error;}finally{this.busy=false;}}
    async toggle(event){if(this.busy)return;this.token='';this.busy=true;const row=this.rows.find(item=>item.Id===event.currentTarget.dataset.id);try{await setActive({deviceId:row.Id,active:!row.HR_Is_Active__c});await refreshApex(this.records);}catch(failure){this.message=failure?.body?.message||error;}finally{this.busy=false;}}
    async copyToken(){try{await navigator.clipboard.writeText(this.token);this.token='';}catch{this.message=once;}}clearToken(){this.token='';}disconnectedCallback(){this.token='';}
}