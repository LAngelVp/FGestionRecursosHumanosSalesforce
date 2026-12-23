import {LightningElement,wire} from 'lwc';
import {refreshApex} from '@salesforce/apex';
import {NavigationMixin} from 'lightning/navigation';
import admin from '@salesforce/customPermission/HR_Manage_Enterprise';
import object from '@salesforce/schema/HR_Company_Policy__c';
import policies from '@salesforce/apex/HR_CompanyPolicyService.policies';
import publish from '@salesforce/apex/HR_CompanyPolicyService.publish';
import accept from '@salesforce/apex/HR_CompanyPolicyService.accept';
import compliance from '@salesforce/apex/HR_CompanyPolicyService.compliance';
import acknowledgements from '@salesforce/apex/HR_PolicyService.acknowledgements';
import acceptedAt from '@salesforce/label/c.HR_ORG_LBL_ACK_DATE';
import documents from '@salesforce/apex/HR_CompanyPolicyService.documents';
import beneficiaries from '@salesforce/apex/HR_VacationService.beneficiaries';
import identity from '@salesforce/apex/HR_Operations.identity';
import settings from '@salesforce/apex/HR_EmployeeFiles.settings';
import pinLabel from '@salesforce/label/c.HR_ASI_LBL_PIN';
import pinError from '@salesforce/label/c.HR_ASI_ERR_PIN';
import {core,employeeOptions,fieldNames,openDialog,validateContainer} from 'c/hrEnterpriseUi';

export default class HrPolicyCenter extends NavigationMixin(LightningElement){
    labels={...core,pinLabel,acceptedAt};admin=admin;object=object;selected;employeeId;busy=false;error='';message='';
    receipts=[];reading=false;readError='';readVersion=0;
    fields=fieldNames('Name Version Category Publish_Date Is_Mandatory Summary');
    self={};@wire(policies) list;@wire(beneficiaries) staff;@wire(settings) limits;
    @wire(identity) receiveIdentity(result){this.self=result;if(this.selected&&!this.employeeId)this.readReceipts();}
    @wire(documents,{policyId:'$selected'}) files;get adminPolicy(){return admin?this.selected:undefined;}
    @wire(compliance,{policyId:'$adminPolicy'}) kpi;
    get choices(){return (this.list.data||[]).map(row=>({value:row.Id,label:row.Name+' · '+row.HR_Version__c}));}
    get people(){return employeeOptions(this.staff.data);}get target(){return this.employeeId||this.self.data?.Id;}
    get receipt(){return this.receipts.find(row=>row.HR_Employee__c===this.target);}
    get delegated(){return this.target&&this.target!==this.self.data?.Id;}get disabled(){return this.busy||this.reading||Boolean(this.readError||this.receipt)||!this.target||!this.selected;}
    get fault(){return this.error||this.readError||((this.list.error||this.files.error||this.kpi.error)?core.ERR_ACCESS:'');}
    async readReceipts(){const version=++this.readVersion,policyId=this.selected,employeeId=this.target;this.receipts=[];this.readError='';this.reading=Boolean(policyId&&employeeId);
        if(!this.reading)return;try{const rows=await acknowledgements({policyId,employeeId});if(version===this.readVersion)this.receipts=rows||[];}
        catch{if(version===this.readVersion)this.readError=core.ERR_ACCESS;}finally{if(version===this.readVersion)this.reading=false;}}
    disconnectedCallback(){this.readVersion++;this.receipts=[];this.reading=false;}
    select(event){if(!validateContainer(event.currentTarget))return;this.selected=event.detail.value;this.message='';this.error='';this.readReceipts();}
    person(event){if(!validateContainer(event.currentTarget))return;this.employeeId=event.detail.value;this.message='';this.error='';this.readReceipts();}
    preview(event){this[NavigationMixin.Navigate]({type:'standard__namedPage',attributes:{pageName:'filePreview'},state:{selectedRecordId:event.currentTarget.dataset.id}});}
    async create(){if(this.busy)return;this.busy=true;this.error='';try{
        const result=await openDialog(core.BTN_PUBLISH,{objectName:object.objectApiName,fields:fieldNames('Name Version Category Is_Mandatory Summary'),requiredFields:fieldNames('Name Version Category'),attachmentMax:this.limits.data?.max,attachmentRequired:true,fileTypes:'.pdf',proofLabel:core.LBL_ATTACHMENT,
            command:(data,unused,selection,file)=>{if(!file)throw Error(core.LBL_ATTACHMENT);return publish({title:data.Name,version:data.HR_Version__c,category:data.HR_Category__c,mandatory:data.HR_Is_Mandatory__c,summary:data.HR_Summary__c||null,fileName:file.name,fileData:file.data});}});
        if(result?.saved){await refreshApex(this.list);this.selected=result.id;await this.readReceipts();this.message=core.MSG_SAVED;}
    }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
    async acknowledge(){if(this.disabled||!validateContainer(this.template))return;this.busy=true;this.message='';this.error='';const policyId=this.selected,employeeId=this.target;try{
        const delegated=this.delegated;const contextLabel=[this.choices.find(row=>row.value===policyId)?.label,this.people.find(row=>row.value===employeeId)?.label].filter(Boolean).join(' · ');
        const result=await openDialog(core.BTN_ACCEPT,{contextLabel,confirmPin:delegated,prompt:delegated?pinLabel:null,promptType:delegated?'password':null,command:async(unused,pin)=>{const id=await accept({policyId,employeeId,pin:delegated?pin:null});if(!id)throw Error(pinError);return id;}});
        if(result?.saved){this.message=core.MSG_SAVED;await this.readReceipts();if(admin)await refreshApex(this.kpi);}
    }catch(failure){this.error=failure?.body?.message||core.ERR_DATA;}finally{this.busy=false;}}
}