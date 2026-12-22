import {LightningElement,api,wire} from 'lwc';
import {getRecord,getFieldValue,notifyRecordUpdateAvailable} from 'lightning/uiRecordApi';
import first from '@salesforce/schema/HR_Employee__c.HR_First_Name__c';
import last from '@salesforce/schema/HR_Employee__c.HR_Last_Name__c';
import code from '@salesforce/schema/HR_Employee__c.HR_Employee_Code__c';
import photo from '@salesforce/schema/HR_Employee__c.HR_Photo_File_Id__c';
import settings from '@salesforce/apex/HR_EmployeeFiles.settings';
import upload from '@salesforce/apex/HR_EmployeeFiles.uploadPhoto';
import reset from '@salesforce/apex/HR_PinService.resetPin';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import {labels,openDialog,validateContainer,validFile} from 'c/hrEnterpriseUi';
export default class HrEmployeeSummary extends LightningElement {
    @api recordId;@api readonly=false;labels=labels;busy=false;message='';
    @wire(getRecord,{recordId:'$recordId',fields:[first,last,code,photo]}) employee;@wire(settings) config;
    get title(){return [getFieldValue(this.employee.data,first),getFieldValue(this.employee.data,last)].filter(Boolean).join(' ');}
    get employeeCode(){return getFieldValue(this.employee.data,code);}
    get initials(){return this.title.split(' ').filter(Boolean).map(s=>s[0]).slice(0,2).join('');}
    get src(){const id=getFieldValue(this.employee.data,photo);return id&&this.config.data?this.config.data.path+id:undefined;}
    get editable(){return admin && !this.readonly;}
    async changePhoto(event){const file=event.target.files?.[0];if(!file||this.busy||!validateContainer(event.currentTarget))return;this.busy=true;
        try{if(!validFile(file,this.config.data?.photoMax,['.jpg','.jpeg','.png']))throw Error();const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onerror=reject;reader.onload=()=>resolve(reader.result.split(',')[1]);reader.readAsDataURL(file);});
            await upload({employeeId:this.recordId,name:file.name,data});await notifyRecordUpdateAvailable([{recordId:this.recordId}]);this.message=labels.HR_GEN_MSG_SAVED;
        }catch{this.message=labels.HR_EMP_ERR_FILE;}finally{this.busy=false;}}
    async pin(){const result=await openDialog(labels.HR_EMP_BTN_RESET_PIN,{prompt:labels.HR_ASI_LBL_PIN,promptType:'password',command:(_,pin)=>reset({employeeId:this.recordId,pin})});if(result?.saved)this.message=labels.HR_EMP_MSG_PIN;}
}