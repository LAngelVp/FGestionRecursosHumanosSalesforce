import {LightningElement,api,wire} from 'lwc';
import {NavigationMixin} from 'lightning/navigation';
import {getObjectInfo,getPicklistValues} from 'lightning/uiObjectInfoApi';
import {refreshApex} from '@salesforce/apex';
import dossier from '@salesforce/schema/HR_Dossier_Item__c';
import categoryField from '@salesforce/schema/HR_Dossier_Item__c.HR_Category__c';
import documents from '@salesforce/apex/HR_EmployeeFiles.documents';
import upload from '@salesforce/apex/HR_EmployeeFiles.upload';
import settings from '@salesforce/apex/HR_EmployeeFiles.settings';
import manage from '@salesforce/customPermission/HR_Manage_Enterprise';
import {labels,col,validateContainer,validFile} from 'c/hrEnterpriseUi';
export default class HrDossierFiles extends NavigationMixin(LightningElement){
    @api recordId;labels=labels;manage=Boolean(manage);filter='';category='';message='';busy=false;
    @wire(getObjectInfo,{objectApiName:dossier}) info;@wire(getPicklistValues,{recordTypeId:'$info.data.defaultRecordTypeId',fieldApiName:categoryField}) categories;
    @wire(documents,{parentId:'$recordId',category:'$filter'}) files;@wire(settings) config;
    columns=[col(labels.HR_EMP_HDR_DOSSIER,'title'),col(labels.HR_EMP_LBL_CATEGORY,'category'),{type:'button',typeAttributes:{label:labels.HR_EMP_BTN_PREVIEW,variant:'base'}},
        {label:labels.HR_GEN_BTN_PDF,type:'url',fieldName:'url',typeAttributes:{label:labels.HR_EMP_BTN_FILES,target:'_blank'}}];
    get choices(){return this.categories.data?.values||[];}get filters(){return [{label:labels.HR_GEN_LBL_ALL,value:''},...this.choices];}
    get disabled(){return this.busy||!this.category||!this.config.data;}
    select(event){if(!validateContainer(event.currentTarget))return;if(event.target.name==='filter')this.filter=event.detail.value;else this.category=event.detail.value;}
    async attach(event){const file=event.target.files?.[0];if(!file||this.disabled||!validateContainer(this.template))return;this.busy=true;this.message='';try{
        if(!validFile(file,this.config.data.max,['.pdf','.png','.jpg','.jpeg']))throw Error();const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result.split(',')[1]);reader.onerror=reject;reader.readAsDataURL(file);});
        await upload({parentId:this.recordId,category:this.category,name:file.name,data});this.filter=this.category;await refreshApex(this.files);this.message=labels.HR_GEN_MSG_SAVED;
    }catch{this.message=labels.HR_EMP_ERR_FILE;}finally{this.busy=false;}}
    preview(event){this[NavigationMixin.Navigate]({type:'standard__namedPage',attributes:{pageName:'filePreview'},state:{selectedRecordId:event.detail.row.document}});}
}