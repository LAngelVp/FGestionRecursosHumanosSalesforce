import {LightningElement,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import {getObjectInfo,getPicklistValues} from 'lightning/uiObjectInfoApi';
import {notifyRecordUpdateAvailable} from 'lightning/uiRecordApi';
import locale from '@salesforce/i18n/locale';
import listRecords from '@salesforce/apex/HR_OrgCatalogService.listRecords';
import saveBranch from '@salesforce/apex/HR_OrgCatalogService.saveBranch';
import saveShift from '@salesforce/apex/HR_OrgCatalogService.saveShift';
import branchObject from '@salesforce/schema/HR_Branch__c';
import shiftObject from '@salesforce/schema/HR_Shift__c';
import daysField from '@salesforce/schema/HR_Shift__c.HR_Work_Days__c';
import branches from '@salesforce/label/c.HR_ORG_HDR_BRANCHES';
import shifts from '@salesforce/label/c.HR_ORG_HDR_SHIFTS';
import createSite from '@salesforce/label/c.HR_ORG_BTN_SITE';
import createShift from '@salesforce/label/c.HR_ORG_BTN_SHIFT';
import lat from '@salesforce/label/c.HR_ORG_LBL_LAT';
import lon from '@salesforce/label/c.HR_ORG_LBL_LON';
import radius from '@salesforce/label/c.HR_ORG_LBL_RADIUS';
import code from '@salesforce/label/c.HR_ORG_LBL_SITE_CODE';
import name from '@salesforce/label/c.HR_ORG_LBL_NAME';
import from from '@salesforce/label/c.HR_ORG_LBL_FROM';
import until from '@salesforce/label/c.HR_ORG_LBL_UNTIL';
import workdays from '@salesforce/label/c.HR_ORG_LBL_WORKDAYS';
import tolerance from '@salesforce/label/c.HR_ORG_LBL_TOLERANCE';
import active from '@salesforce/label/c.HR_ORG_LBL_ENABLED';
import save from '@salesforce/label/c.HR_GEN_BTN_SAVE';
import cancel from '@salesforce/label/c.HR_GEN_BTN_CANCEL';
import edit from '@salesforce/label/c.HR_GEN_BTN_EDIT';
import saved from '@salesforce/label/c.HR_GEN_MSG_SAVED';
import failed from '@salesforce/label/c.HR_GEN_ERR_SAVE';
import previous from '@salesforce/label/c.HR_ORG_BTN_PREV';
import next from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import noRows from '@salesforce/label/c.HR_ORG_MSG_EMPTY_PAGE';
import {describeInputs,readInputs,validateContainer,controlProps} from 'c/hrEnterpriseUi';

const clock=new Intl.DateTimeFormat(locale,{hour:'2-digit',minute:'2-digit',timeZone:'UTC'});
function displayTime(value){if(value==null)return '';const time=typeof value==='number'?new Date(value):new Date('1970-01-01T'+String(value).replace(/Z$/,'')+'Z');return Number.isNaN(time.getTime())?'':clock.format(time);}
export default class HrOrgCatalogAdmin extends LightningElement{
    controls=controlProps;
    @wire(getObjectInfo,{objectApiName:branchObject}) branchInfo;
    get schema(){return (this.site?this.branchInfo:this.info)?.data?.fields;}
    get scalars(){const names=this.site?['Name','HR_Code__c','HR_Geofence_Radius_Meters__c']:['Name','HR_Tolerance_Minutes__c'];return describeInputs(names,this.schema,this.rows.find(row=>row.Id===this.recordId)||{},names,Boolean(this.recordId));}
    labels={branches,shifts,lat,lon,radius,code,name,from,until,workdays,tolerance,active,save,cancel,edit,previous,next,noRows};
    modes=[{label:branches,value:'branches'},{label:shifts,value:'shifts'}];catalog='branches';cursor=null;trail=[];editing=false;recordId;latitude;longitude;busy=false;message='';failure='';
    @wire(listRecords,{catalog:'$catalog',afterId:'$cursor'}) page;
    @wire(getObjectInfo,{objectApiName:shiftObject}) info;
    @wire(getPicklistValues,{recordTypeId:'$info.data.defaultRecordTypeId',fieldApiName:daysField}) dayOptions;
    get site(){return this.catalog==='branches';}get object(){return this.site?branchObject:shiftObject;}get createLabel(){return this.site?createSite:createShift;}
    get rows(){const names=new Map((this.dayOptions.data?.values||[]).map(option=>[option.value,option.label]));return (this.page.data?.records||[]).map(row=>({...row,coords:[row.HR_Geo_Location__Latitude__s,row.HR_Geo_Location__Longitude__s].filter(v=>v!=null).join(', '),begin:displayTime(row.HR_Start_Time__c),end:displayTime(row.HR_End_Time__c),days:(row.HR_Work_Days__c||'').split(';').filter(Boolean).map(day=>names.get(day)||day).join(', ')}));}
    get hasRows(){return this.rows.length>0;}get noPrev(){return this.busy||!this.trail.length;}get noNext(){return this.busy||!this.page.data?.afterId;}get fault(){return this.failure||(this.page.error?failed:'');}
    switchMode(event){if(!validateContainer(event.currentTarget))return;this.catalog=event.detail.value;this.cursor=null;this.trail=[];this.cancel();this.message='';}
    navigate(event){if(this.busy)return;this.cancel();if(event.currentTarget.name==='next'&&this.page.data?.afterId){this.trail=[...this.trail,this.cursor];this.cursor=this.page.data.afterId;}else if(event.currentTarget.name==='prev'&&this.trail.length){this.cursor=this.trail[this.trail.length-1];this.trail=this.trail.slice(0,-1);}}
    open(event){const id=event.currentTarget.dataset.id;const row=this.rows.find(item=>item.Id===id);this.recordId=id||undefined;this.latitude=row?.HR_Geo_Location__Latitude__s??null;this.longitude=row?.HR_Geo_Location__Longitude__s??null;this.failure='';this.message='';this.editing=true;}
    cancel(){this.editing=false;this.recordId=undefined;this.failure='';}
    async submit(event){event.preventDefault();if(this.busy||!this.schema)return;const values=readInputs(event.currentTarget,event.detail.fields);
        if(!validateContainer(event.currentTarget,{metadata:this.schema,values,onError:message=>{this.failure=message;}}))return;
        if(this.recordId)values.Id=this.recordId;if(Array.isArray(values.HR_Work_Days__c)){values.HR_Work_Days__c=values.HR_Work_Days__c.join(';');}
        this.busy=true;this.failure='';try{const id=await (this.site?saveBranch:saveShift)({input:values});this.cancel();this.message=saved;await Promise.all([notifyRecordUpdateAvailable([{recordId:id}]),refreshApex(this.page)]);this.dispatchEvent(new CustomEvent('healthchange'));}catch(error){this.failure=error?.body?.message||failed;}finally{this.busy=false;}
    }
}