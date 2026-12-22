import {LightningElement,api,wire} from 'lwc';
import {NavigationMixin} from 'lightning/navigation';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import employee from '@salesforce/schema/HR_Employee__c';
import issue from '@salesforce/apex/HR_CoreDocuments.issue';
import {core,validateContainer} from 'c/hrEnterpriseUi';

export default class HrCoreDocuments extends NavigationMixin(LightningElement){
    @api employeeId;@api requestId;@api allowLetter=false;
    labels=core;selected='letter';includeSalary=false;busy=false;message='';error='';
    @wire(getObjectInfo,{objectApiName:employee}) info;
    get kind(){return this.allowLetter?this.selected:'assets';}
    get choices(){return [...(this.allowLetter?[{label:core.HDR_LETTER,value:'letter'}]:[]),{label:core.HDR_RECEIPT,value:'assets'}];}
    get salaryOption(){return this.kind==='letter'&&Boolean(this.info.data?.fields.HR_Current_Salary__c);}
    select(event){this.selected=event.detail.value;this.includeSalary=false;this.message='';this.error='';}
    salary(event){this.includeSalary=event.target.checked;}
    async deliver(event){
        if(this.busy||!this.employeeId||!validateContainer(this.template))return;this.busy=true;this.message='';this.error='';const email=event.currentTarget.name==='email';
        try{const url=await issue({employeeId:this.employeeId,requestId:this.kind==='letter'?this.requestId||null:null,kind:this.kind,includeSalary:this.salaryOption&&this.includeSalary,email});
            if(email)this.message=core.MSG_SENT;else this[NavigationMixin.Navigate]({type:'standard__webPage',attributes:{url}});
        }catch(failure){this.error=failure?.body?.message||core.ERR_MAIL;}finally{this.busy=false;}
    }
}