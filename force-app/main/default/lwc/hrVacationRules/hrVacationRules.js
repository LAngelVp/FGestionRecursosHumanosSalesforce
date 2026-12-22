import {LightningElement,api,wire} from 'lwc';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import {refreshApex} from '@salesforce/apex';
import object from '@salesforce/schema/HR_Vacation_Policy_Rule__c';
import rules from '@salesforce/apex/HR_VacationRuleService.rules';
import saveRules from '@salesforce/apex/HR_VacationRuleService.saveRules';
import removeRule from '@salesforce/apex/HR_VacationRuleService.removeRule';
import {core,fieldNames,openDialog} from 'c/hrEnterpriseUi';

export default class HrVacationRules extends LightningElement{
    @api country;labels=core;busy=false;error='';drafts=[];fields=fieldNames('Min_Years Max_Years Entitled_Days Is_Active');
    @wire(getObjectInfo,{objectApiName:object}) info;@wire(rules,{country:'$country'}) list;
    get columns(){const fields=this.info.data?.fields;if(!fields)return [];return [...this.fields.map(name=>({label:fields[name]?.label,fieldName:name,type:name==='HR_Is_Active__c'?'boolean':'number',editable:true})),{type:'button-icon',fixedWidth:48,typeAttributes:{name:'delete',iconName:'utility:delete',title:core.BTN_DELETE,alternativeText:core.BTN_DELETE,disabled:this.busy}}];}
    get fault(){return this.error||(this.list.error?core.ERR_BAND:'');}
    async command(action){if(this.busy)return;this.busy=true;this.error='';try{if(await action()){this.drafts=[];await refreshApex(this.list);}}catch(failure){this.error=failure?.body?.message||core.ERR_BAND;}finally{this.busy=false;}}
    add(){return this.command(async()=>{const result=await openDialog(core.BTN_RULE,{objectName:object.objectApiName,fields:this.fields,requiredFields:this.fields.slice(0,3),defaults:{HR_Is_Active__c:true},command:data=>saveRules({country:this.country,changes:[data]})});return result?.saved;});}
    save(event){const edits=event.detail.draftValues;this.drafts=edits;return this.command(async()=>{const changes=edits.map(edit=>{const row={...this.list.data.find(item=>item.Id===edit.Id),...edit};return {Id:edit.Id,...Object.fromEntries(this.fields.map(name=>[name,row[name]]))};});await saveRules({country:this.country,changes});return true;});}
    remove(event){const ruleId=event.detail.row.Id;return this.command(async()=>{const result=await openDialog(core.BTN_DELETE,{command:()=>removeRule({country:this.country,ruleId})});return result?.saved;});}
}