import { LightningElement, wire } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { NavigationMixin } from 'lightning/navigation';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import resource from '@salesforce/resourceUrl/HR_PdfReader';
import openings from '@salesforce/apex/HR_RecruitmentQuickController.openings';
import applyCandidate from '@salesforce/apex/HR_RecruitmentQuickController.applyCandidate';
import settings from '@salesforce/apex/HR_EmployeeFiles.settings';
import candidate from '@salesforce/schema/HR_Candidate__c';
import application from '@salesforce/schema/HR_Application__c';
import {labels,fieldNames,describeInputs,readInputs,validateContainer,validFile,messages} from 'c/hrEnterpriseUi';
import { contacts } from './contacts';

export default class HrCandidateQuickApply extends NavigationMixin(LightningElement) {
    labels=labels;messages=messages;objectName=candidate.objectApiName;fields=fieldNames('Full_Name Email Phone LinkedIn_URL Current_Title Years_Experience Expected_Salary Location Notes Source');
    @wire(getObjectInfo,{objectApiName:candidate}) info;
    get formFields(){return describeInputs(this.fields,this.info.data?.fields,{HR_Full_Name__c:this.name,HR_Email__c:this.email,HR_Phone__c:this.phone,HR_LinkedIn_URL__c:this.linkedin},fieldNames('Full_Name Email'));}
    name='';email='';phone='';linkedin='';vacancyId='';file;message='';busy=false;reader;created;
    @wire(openings) available; @wire(settings) config;
    get choices(){return (this.available.data||[]).map(v=>({label:[v.name,v.position,v.department,v.branch].filter(Boolean).join(' · '),value:v.id}));}
    get disabled(){return this.busy||!this.info.data||!this.file||!this.vacancyId||!this.config.data;}
    select(event){this.vacancyId=event.detail.value;}
    prevent(event){event.preventDefault();}
    drop(event){event.preventDefault();return this.read(event.dataTransfer?.files?.[0]);}
    choose(event){return this.read(event.target.files?.[0]);}
    async read(file){if(!file||this.busy)return;this.file=undefined;this.created=undefined;this.message='';this.name='';this.email='';this.phone='';this.linkedin='';
        if(!validFile(file,this.config.data?.max,['.pdf'])){this.message=labels.HR_EMP_ERR_FILE;return;}
        this.file=file;this.busy=true;let parser;
        try{if(!this.reader)this.reader=loadScript(this,resource+'/worker.js').then(()=>loadScript(this,resource+'/parser.js'));await this.reader;
            parser=new window.PdfParse.PDFParse({data:new Uint8Array(await file.arrayBuffer()),isEvalSupported:false,useWorkerFetch:false,useWasm:false,useSystemFonts:false,disableFontFace:true});
            const result=await parser.getText({first:this.config.data.pages});const fields=contacts(result.pages.map(p=>p.text).join('\n'));
            this.name=fields.name;this.email=fields.email;this.phone=fields.phone;this.linkedin=fields.linkedin;if(!fields.name||!fields.email)this.message=labels.HR_ATS_MSG_MANUAL;
        }catch{this.reader=undefined;this.message=labels.HR_ATS_MSG_MANUAL;}finally{try{if(parser)await parser.destroy();}finally{this.busy=false;}}}
    async submit(event){event.preventDefault();if(this.disabled)return;const fields=readInputs(event.currentTarget,event.detail.fields);if(!validateContainer(this.template,{metadata:this.info.data.fields,values:fields,onError:message=>{this.message=message;}}))return;this.busy=true;this.message='';const file=this.file;fields.sobjectType=this.objectName;
        try{const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onerror=reject;reader.onload=()=>resolve(reader.result.split(',')[1]);reader.readAsDataURL(file);});
            this.created=await applyCandidate({vacancyId:this.vacancyId,candidate:fields,name:file.name,data});
            this.message=labels.HR_ATS_MSG_SAVED;this.file=undefined;this.name='';this.email='';this.phone='';this.linkedin='';this.template.querySelectorAll('[data-field]').forEach(input=>{input.value='';input.setCustomValidity('');});this.template.querySelectorAll('lightning-input-field').forEach(input=>input.reset());
        }catch{this.message=labels.HR_ATS_ERR_APPLY;}finally{this.busy=false;}}
    open(){this[NavigationMixin.Navigate]({type:'standard__recordPage',attributes:{recordId:this.created,objectApiName:application.objectApiName,actionName:'view'}});}
}