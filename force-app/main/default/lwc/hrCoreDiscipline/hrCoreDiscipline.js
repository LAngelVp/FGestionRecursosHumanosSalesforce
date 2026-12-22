import {LightningElement,api,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import {NavigationMixin} from 'lightning/navigation';
import acts from '@salesforce/apex/HR_ServiceRequestService.acts';
import object from '@salesforce/schema/HR_Disciplinary_Action__c';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import {core,fieldNames,openDialog,labels,validateContainer} from 'c/hrEnterpriseUi';

export default class HrCoreDiscipline extends NavigationMixin(LightningElement){
    @api recordId;labels={...core,...labels};object=object;selected;busy=false;
    fields=fieldNames('Action_Type Incident_Date Description Policy_Clause Witnesses Resolution Status');
    @wire(acts,{employeeId:'$recordId'}) records;@wire(getObjectInfo,{objectApiName:object}) info;
    get choices(){return (this.records.data||[]).map(row=>({value:row.Id,label:row.Name}));}
    get current(){return this.choices.find(row=>row.value===this.selected)?.value;}
    get canCreate(){return this.info?.data?.createable===true;}get canEdit(){return this.info?.data?.updateable===true;}
    select(event){if(validateContainer(event.currentTarget))this.selected=event.detail.value;}
    async edit(event){if(this.busy)return;this.busy=true;try{const id=event.currentTarget.name==='edit'?this.current:null;
        const result=await openDialog(id?labels.HR_GEN_BTN_EDIT:core.BTN_DISCIPLINE,{objectName:object.objectApiName,recordId:id,fields:this.fields,requiredFields:fieldNames('Action_Type Incident_Date Description'),defaults:id?{}:{HR_Employee__c:this.recordId}});
        if(result?.saved){await refreshApex(this.records);this.selected=result.id;}
    }finally{this.busy=false;}}
    files(){this[NavigationMixin.Navigate]({type:'standard__recordRelationshipPage',attributes:{recordId:this.current,objectApiName:object.objectApiName,relationshipApiName:'AttachedContentDocuments',actionName:'view'}});}
}