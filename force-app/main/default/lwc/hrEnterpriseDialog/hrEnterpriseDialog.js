import { api, wire } from 'lwc';
import LightningModal from 'lightning/modal';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import {getRecord} from 'lightning/uiRecordApi';
import validationCountry from '@salesforce/apex/HR_PolicyService.validationCountry';
import {defaultFields,stepsFor} from './wizard';
import nextLabel from '@salesforce/label/c.HR_ORG_BTN_NEXT';
import previousLabel from '@salesforce/label/c.HR_ORG_BTN_PREV';
import cancelLabel from '@salesforce/label/c.HR_GEN_BTN_CANCEL';
import saveLabel from '@salesforce/label/c.HR_GEN_BTN_SAVE';
import failLabel from '@salesforce/label/c.HR_GEN_ERR_SAVE';
import daysLabel from '@salesforce/label/c.HR_ASI_LBL_CALENDAR_DAYS';
import proofLabel from '@salesforce/label/c.HR_VAC_LBL_PROOF';
import fileError from '@salesforce/label/c.HR_EMP_ERR_FILE';

export default class HrEnterpriseDialog extends LightningModal {
    @api heading; @api objectName; @api recordId; @api fields; @api readonly = false;
    @api command; @api prompt; @api promptType; @api initialPrompt; @api tableRows; @api tableColumns; @api dateRange;
    @api requiredFields = []; @api disabledFields = []; @api errorLabel;
    @api selection; @api options; @api selectionLabel;
    @api nation;
    @api validation; @api contextLabel; @api confirmPin=false; @api promptRequired=false; @api promptMax=1000; @api attachmentRequired=false;
    nextLabel=nextLabel;previousLabel=previousLabel;stepIndex=0;ready=false;dirty=new Set();
    @wire(getObjectInfo,{objectApiName:'$objectName'}) info;
    draft={};
    get editId(){return this.editable&&this.info?.data&&this.recordId?this.recordId:undefined;}
    get identityField(){return this.editId?[this.objectName+'.Id']:undefined;}
    get recordFields(){if(!this.editId)return undefined;const names=new Set(this.names);if(names.has('HR_Termination_Date__c'))names.add('HR_Hire_Date__c');if(this.needsCountry)for(const field of ['HR_Country__c','HR_Country_Code__c','HR_Branch__c'])names.add(field);return [...names].filter(name=>name!=='HR_SSN__c'&&this.info.data.fields[name]).map(name=>this.objectName+'.'+name);}
    @wire(getRecord,{recordId:'$editId',fields:'$identityField',optionalFields:'$recordFields'}) record;
    @api defaults={};@api attachmentMax;@api proofLabel=proofLabel;@api fileTypes='.pdf,.png,.jpg,.jpeg';file;fileInvalid=false;
    cancelLabel = cancelLabel; saveLabel = saveLabel; daysLabel = daysLabel;
    busy = false; error = ''; days; answer;
    dates = {};
    connectedCallback() { this.answer = this.initialPrompt ?? ''; }
    get names(){const metadata=this.info?.data?.fields||{};return (this.fields||defaultFields(this.objectName)).filter(name=>metadata[name]&&(metadata[name][this.recordId?'updateable':'createable']||this.disabledFields.includes(name)));}
    get needsCountry(){return this.names.some(name=>this.validation.countrySpecific(name));}
    get explicitCountry(){return this.baseValues.HR_Country__c||this.baseValues.HR_Country_Code__c||this.nation;}
    get validationBranch(){return this.needsCountry&&!this.explicitCountry?(this.baseValues.HR_Branch__c||null):undefined;}
    @wire(validationCountry,{branchId:'$validationBranch'}) countryContext;
    get activeCountry(){return this.explicitCountry||this.countryContext?.data;}
    get steps(){return stepsFor(this.objectName,this.names,this.confirmPin||(this.secretPrompt&&Boolean(this.objectName)));}
    get currentStep(){return String(this.stepIndex);}get stepLabel(){return this.steps[this.stepIndex]?.label;}
    get editable(){return !this.hasTable&&!this.readonly;}get multiStep(){return this.editable&&this.steps.length>1;}
    get hasPrevious(){return this.stepIndex>0;}get canAdvance(){return this.editable&&this.stepIndex<this.steps.length-1;}
    get notReady(){return this.busy||Boolean(this.objectName&&(!this.info?.data||!this.ready||!this.names.length||this.recordId&&!this.record?.data||this.needsCountry&&!this.activeCountry));}
    get fault(){return this.error||((this.info?.error||this.record?.error||this.needsCountry&&!this.explicitCountry&&this.countryContext?.error)?failLabel:'');}
    get showPrompt(){return this.prompt&&!this.canAdvance;}get firstExtrasStyle(){return this.stepIndex===0?'slds-var-m-top_small':'slds-hide';}
    get baseValues(){const fields=this.record?.data?.fields||{};return {...Object.fromEntries(Object.entries(fields).map(([name,field])=>[name,field.value])),...this.defaults,...this.draft};}
    get formFields(){const current=this.steps[this.stepIndex]?.fields||[],base=this.baseValues;return this.names.map(name=>{
        const meta=this.info.data.fields[name],disabled=this.disabledFields.includes(name),needed=this.requiredFields.includes(name)||meta.required;
        const rule=this.validation.fieldRule(name,meta,{required:needed,country:this.activeCountry});return {name,label:meta.label,initial:Object.hasOwn(this.defaults||{},name),value:base[name],required:needed,disabled,rule,
            input:rule.type!=='native'&&rule.type!=='textarea',area:rule.type==='textarea',props:this.validation.inputProps(rule),style:current.includes(name)?'slds-col slds-size_1-of-1 slds-medium-size_1-of-2 slds-var-p-around_x-small':'slds-hide'};});}
    get promptRule(){return this.secretPrompt?{...this.validation.rules.pin,required:true}:this.numberPrompt?{...this.validation.rules.score,required:this.promptRequired}:{type:'textarea',minLength:this.promptRequired?10:0,maxLength:this.promptMax,required:this.promptRequired};}
    get promptProps(){return this.validation.inputProps(this.promptRule);}
    get requiredMessage(){return this.validation.messages.required;}
    loaded(){this.ready=true;}
    chooseFile(event){this.file=event.target.files?.[0];const allowed=this.fileTypes.split(',').map(ext=>ext.trim().toLowerCase());this.fileInvalid=Boolean(this.file&&(!this.file.size||this.file.size>this.attachmentMax||!allowed.some(ext=>this.file.name.toLowerCase().endsWith(ext))));this.error=this.fileInvalid?fileError:'';}
    async attachment(){if(!this.file)return null;if(this.fileInvalid)throw Error(fileError);const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result.split(',')[1]);reader.onerror=()=>reject(Error(fileError));reader.readAsDataURL(this.file);});return {name:this.file.name,data};}
    get hasTable() { return Array.isArray(this.tableRows); }
    get numberPrompt() { return this.promptType === 'number'; }
    get secretPrompt() { return this.promptType === 'password'; }
    selectOption(event) { this.selection=event.detail.value; }
    get hasDays() { return this.days !== undefined; }
    cancel() { if (!this.busy){if(this.secretPrompt)this.answer='';this.close();} }
    keydown(event){if(event.key!=='Escape'||event.defaultPrevented||event.isComposing)return;event.preventDefault();event.stopPropagation();this.cancel();}
    answerChange(event) { this.answer = event.target.value; }
    changed(event) {
        const name=event.target.dataset.field;this.dirty.add(name);
        if(event.target.localName!=='lightning-input-field'){const rule=this.validation.fieldRule(name,this.info.data.fields[name],{country:this.activeCountry});const value=this.validation.normalize(event.target.value,rule);this.draft={...this.draft,[name]:value};if(event.target.value!==value)event.target.value=value;}
        else if(name==='HR_Branch__c'){const value=event.target.value;this.draft={...this.draft,[name]:Array.isArray(value)?value[0]||null:value};}
        if (!this.dateRange) return;
        this.dates[name] = event.target.value;
        const [start, end] = this.dateRange.map(name => Date.parse(this.dates[name]));
        this.days = Number.isFinite(start) && end >= start ? Math.round((end - start) / 86400000) + 1 : undefined;
    }
    async invoke(values) {
        if (this.busy) return;
        this.busy = true; this.error = '';
        try { const answer=this.answer;if(this.secretPrompt)this.answer='';const result = await this.command(values, answer,this.selection,await this.attachment()); this.close({ saved: true, id: result }); }
        catch (failure) { this.error = failure?.body?.message || failure?.message || this.errorLabel || failLabel; }
        finally { this.busy = false; }
    }
    collect(){const result={...this.baseValues};for(const control of this.template.querySelectorAll('[data-field]')){const name=control.dataset.field;const raw=control.value;const meta=this.info.data.fields[name];result[name]=Array.isArray(raw)?(meta.dataType==='MultiPicklist'?raw.join(';'):raw[0]??null):raw;}return result;}
    valid(){this.error='';const values=this.collect();const ok=this.validation.validateContainer(this.template,{metadata:this.info?.data?.fields,values,country:this.activeCountry,overrides:{answer:this.promptRule},onError:message=>{this.error=message;}});if(this.fileInvalid){this.error=fileError;return false;}return ok;}
    move(index){this.stepIndex=index;this.error='';Promise.resolve().then(()=>this.template.querySelector('[data-heading]')?.focus());}
    previous(){if(!this.busy&&this.hasPrevious){if(this.secretPrompt)this.answer='';this.move(this.stepIndex-1);}}
    advance(){if(!this.notReady&&this.canAdvance&&this.valid())this.move(this.stepIndex+1);}
    submit(event){event.preventDefault();if(this.canAdvance)this.advance();else this.confirm();}
    confirm(){if(this.notReady||!this.editable||this.canAdvance||!this.valid())return;const all=this.collect(),values={...this.defaults},cross=this.validation.recordErrors(all);
        for(const field of this.formFields){const name=field.name;const value=this.validation.normalize(all[name],field.rule);const problem=!field.disabled&&(cross[name]||this.validation.issue(value,field.rule));
            if(problem){const index=this.steps.findIndex(step=>step.fields.includes(name));this.move(index);this.error=problem;Promise.resolve().then(()=>this.valid());return;}
            if((this.command||!field.disabled)&&(this.command||!this.recordId||this.dirty.has(name))&&(value!=null&&value!==''||this.dirty.has(name))){values[name]=field.rule.type==='number'&&value!==''&&value!=null?Number(value):value===''?null:value;}}
        if(this.command){this.invoke(values);return;}this.busy=true;try{this.template.querySelector('lightning-record-edit-form').submit(values);}catch{this.failed();}}
    success(event) { this.busy = false; this.close({ saved: true, id: event.detail.id }); }
    failed() { this.busy = false; this.error = this.errorLabel || failLabel; }
}