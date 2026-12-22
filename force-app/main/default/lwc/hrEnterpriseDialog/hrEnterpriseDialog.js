import { api } from 'lwc';
import LightningModal from 'lightning/modal';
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
    @api defaults={};@api attachmentMax;@api proofLabel=proofLabel;@api fileTypes='.pdf,.png,.jpg,.jpeg';file;fileInvalid=false;
    cancelLabel = cancelLabel; saveLabel = saveLabel; daysLabel = daysLabel;
    busy = false; error = ''; days; answer;
    dates = {};
    connectedCallback() { this.answer = this.initialPrompt ?? ''; }
    get formFields() { return (this.fields || []).map(name => ({ name, initial:Object.hasOwn(this.defaults||{},name), value:this.defaults?.[name],required: this.requiredFields.includes(name), disabled: this.disabledFields.includes(name) })); }
    chooseFile(event){this.file=event.target.files?.[0];this.fileInvalid=Boolean(this.file&&this.file.size>this.attachmentMax);this.error=this.fileInvalid?fileError:'';}
    async attachment(){if(!this.file)return null;if(this.fileInvalid)throw Error(fileError);const data=await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(reader.result.split(',')[1]);reader.onerror=()=>reject(Error(fileError));reader.readAsDataURL(this.file);});return {name:this.file.name,data};}
    get hasTable() { return Array.isArray(this.tableRows); }
    get numberPrompt() { return this.promptType === 'number'; }
    get secretPrompt() { return this.promptType === 'password'; }
    selectOption(event) { this.selection=event.detail.value; }
    get hasDays() { return this.days !== undefined; }
    get fullForm() { return Boolean(this.objectName && !this.fields); }
    get standardMode() { return this.readonly ? 'readonly' : 'edit'; }
    cancel() { if (!this.busy) this.close(); }
    answerChange(event) { this.answer = event.target.value; }
    changed(event) {
        if (!this.dateRange) return;
        this.dates[event.target.fieldName] = event.target.value;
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
    submit(event) {
        event.preventDefault(); if (this.busy) return;
        if (this.command) { this.invoke(event.detail.fields); return; }
        this.busy = true; this.template.querySelector('lightning-record-edit-form').submit({...this.defaults,...event.detail.fields});
    }
    confirm() { this.invoke({}); }
    success(event) { this.busy = false; this.close({ saved: true, id: event.detail.id }); }
    failed() { this.busy = false; this.error = this.errorLabel || failLabel; }
}