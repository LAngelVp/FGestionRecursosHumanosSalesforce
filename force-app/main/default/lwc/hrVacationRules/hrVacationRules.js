import {LightningElement,api,wire} from 'lwc';
import {getObjectInfo} from 'lightning/uiObjectInfoApi';
import {refreshApex} from '@salesforce/apex';
import object from '@salesforce/schema/HR_Vacation_Policy_Rule__c';
import rules from '@salesforce/apex/HR_VacationRuleService.rules';
import saveRules from '@salesforce/apex/HR_VacationRuleService.saveRules';
import removeRule from '@salesforce/apex/HR_VacationRuleService.removeRule';
import {core,fieldNames,openDialog,issue,fieldRule,recordErrors,validateContainer} from 'c/hrEnterpriseUi';

export default class HrVacationRules extends LightningElement{
    @api country;labels=core;busy=false;error='';drafts=[];fields=fieldNames('Min_Years Max_Years Entitled_Days Is_Active');
    @wire(getObjectInfo,{objectApiName:object}) info;@wire(rules,{country:'$country'}) list;
    tableErrors;
    get columns(){const fields=this.info.data?.fields;if(!fields)return [];return [...this.fields.map(name=>({label:fields[name]?.label,fieldName:name,type:name==='HR_Is_Active__c'?'boolean':'number',editable:true})),{type:'button-icon',fixedWidth:48,typeAttributes:{name:'delete',iconName:'utility:delete',title:core.BTN_DELETE,alternativeText:core.BTN_DELETE,disabled:this.busy}}];}
    get fault(){return this.error||(this.list.error?core.ERR_BAND:'');}
    async command(action){if(this.busy)return;this.busy=true;this.error='';try{if(await action()){this.drafts=[];await refreshApex(this.list);}}catch(failure){this.error=failure?.body?.message||core.ERR_BAND;}finally{this.busy=false;}}
    add(){return this.command(async()=>{const result=await openDialog(core.BTN_RULE,{objectName:object.objectApiName,fields:this.fields,requiredFields:this.fields.slice(0,3),defaults:{HR_Is_Active__c:true},command:data=>saveRules({country:this.country,changes:[data]})});return result?.saved;});}
    save(event){const edits=event.detail.draftValues;this.drafts=edits;this.tableErrors=undefined;if(!validateContainer(this.template)||!this.info.data||!this.list.data)return;
        const byId=new Map(edits.map(edit=>[edit.Id,edit])),rows=this.list.data.map(item=>({...item,...byId.get(item.Id)})),errors={};
        const add=(id,name,message)=>{const row=errors[id]??={title:core.ERR_BAND,messages:[],fieldNames:[]};row.messages.push(message);row.fieldNames.push(name);};
        for(const row of rows.filter(item=>byId.has(item.Id))){const cross=recordErrors(row);for(const field of this.fields.slice(0,3)){const problem=cross[field]||issue(row[field],fieldRule(field,this.info.data.fields[field],{required:true}));if(problem)add(row.Id,field,problem);}}
        const active=rows.filter(row=>row.HR_Is_Active__c).sort((left,right)=>Number(left.HR_Min_Years__c)-Number(right.HR_Min_Years__c));let previous;
        for(const row of active){if(previous&&Number(previous.HR_Max_Years__c)>=Number(row.HR_Min_Years__c)){add(byId.has(previous.Id)?previous.Id:row.Id,'HR_Min_Years__c',core.ERR_BAND);}if(!previous||Number(row.HR_Max_Years__c)>Number(previous.HR_Max_Years__c))previous=row;}
        if(Object.keys(errors).length){this.tableErrors={rows:errors};this.error=core.ERR_BAND;this.template.querySelector('lightning-datatable')?.focus();return;}
        return this.command(async()=>{const changes=rows.filter(row=>byId.has(row.Id)).map(row=>({Id:row.Id,...Object.fromEntries(this.fields.map(field=>[field,field==='HR_Is_Active__c'?row[field]:Number(row[field])]))}));await saveRules({country:this.country,changes});return true;});}
    remove(event){const ruleId=event.detail.row.Id;return this.command(async()=>{const result=await openDialog(core.BTN_DELETE,{command:()=>removeRule({country:this.country,ruleId})});return result?.saved;});}
}