import required from '@salesforce/label/c.HR_UX_ERR_REQUIRED';
import format from '@salesforce/label/c.HR_UX_ERR_FORMAT';
import length from '@salesforce/label/c.HR_UX_ERR_LENGTH';
import range from '@salesforce/label/c.HR_UX_ERR_RANGE';
import stepError from '@salesforce/label/c.HR_UX_ERR_STEP';
import order from '@salesforce/label/c.HR_UX_ERR_ORDER';
import payment from '@salesforce/label/c.HR_UX_ERR_PAY_DATE';
import birth from '@salesforce/label/c.HR_UX_ERR_BIRTH';
import bounds from '@salesforce/label/c.HR_UX_ERR_BOUNDS';
import nameError from '@salesforce/label/c.HR_UX_ERR_NAME';
import codeError from '@salesforce/label/c.HR_UX_ERR_CODE';
import emailError from '@salesforce/label/c.HR_UX_ERR_EMAIL';
import phoneError from '@salesforce/label/c.HR_UX_ERR_PHONE';
import rfcError from '@salesforce/label/c.HR_UX_ERR_RFC';
import pinError from '@salesforce/label/c.HR_UX_ERR_PIN';
import urlError from '@salesforce/label/c.HR_UX_ERR_URL';
import fieldError from '@salesforce/label/c.HR_UX_ERR_FIELD';
import siteError from '@salesforce/label/c.HR_ORG_ERR_SITE';
import shiftError from '@salesforce/label/c.HR_ORG_ERR_SHIFT';

const text = (type,minLength,maxLength,expression,message=format) => ({type,minLength,maxLength,pattern:expression.source,message});
export const rules = {
    person:text('text',2,80,/^[\p{L}\p{M}'\u2019 .\-]{2,80}$/u,nameError),
    code:text('text',2,40,/^[A-Za-z0-9_\-]{2,40}$/,codeError),
    email:text('email',3,80,/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/,emailError),
    phone:text('tel',10,15,/^[0-9+\-\s\(\)]{10,15}$/,phoneError),
    rfc:{...text('text',12,13,/^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$/,rfcError),upper:true},
    curp:{...text('text',18,18,/^[A-Z]{4}\d{6}[HM][A-Z]{5}[A-Z0-9]\d$/),upper:true},
    nss:text('text',11,11,/^\d{11}$/),postal:text('text',5,5,/^\d{5}$/),bank:text('text',10,18,/^\d{10,18}$/),
    internationalId:text('text',1,80,/^[A-Za-z0-9]+(?:[ \-][A-Za-z0-9]+)*$/),
    pin:text('password',6,8,/^\d{6,8}$/,pinError),url:text('url',1,255,/^https?:\/\/[^\s\/$.?#][^\s]*$/,urlError),
    country:{...text('text',2,5,/^[A-Z]{2,5}$/),upper:true}, search:{type:'search',maxLength:80},
    device:{type:'text',minLength:2,maxLength:80},token:text('password',64,64,/^[0-9A-Fa-f]{64}$/),
    reason:{type:'textarea',minLength:10,maxLength:2000,required:true},note:{type:'textarea',maxLength:2000},
    salary:{type:'number',min:0.01,max:99999999999999.99,step:0.01,formatter:'currency'},date:{type:'date'},
    score:{type:'number',min:0,max:100,step:0.01,formatter:'decimal'},
    latitude:{type:'number',min:-90,max:90,step:0.000001,formatter:'decimal'},longitude:{type:'number',min:-180,max:180,step:0.000001,formatter:'decimal'}
};
const fieldKinds = {
    First_Name:'person',Last_Name:'person',Full_Name:'person',Legal_Name:'person',Contact_Name:'person',Instructor:'person',
    Code:'code',Employee_Code:'code',Country:'country',Country_Code:'country',Tax_ID:'rfc',Company_Tax_ID:'rfc',CURP:'curp',SSN:'nss',NSS:'nss',
    Postal_Code:'postal',Zip_Code:'postal',Bank_Account:'bank',CLABE:'bank',Email:'email',Personal_Email:'email',Approver_Email:'email',Phone:'phone',LinkedIn_URL:'url',Logo_URL:'url',
    Overall_Score:'score',Self_Score:'score',Manager_Score:'score',Score:'score',Geo_Location__Latitude__s:'latitude',Geo_Location__Longitude__s:'longitude'
};
const ids = name => name?.replace(/^HR_/,'').replace(/__c$/,'');
const regionalKinds=new Set(['rfc','curp','nss','postal']);
const countrySpecific=name=>regionalKinds.has(fieldKinds[ids(name)]);
const localRule=(kind,country)=>regionalKinds.has(kind)&&country?.trim().toUpperCase()!=='MX'?rules.internationalId:rules[kind];
const msg = (label,...args) => label.replace(/\{(\d+)\}/g,(_,index)=>String(args[Number(index)]));
const blank = value => value == null || typeof value==='string' && !value.trim() || Array.isArray(value) && !value.length;
export const messages = {required,format,order,payment,birth,bounds};

export function fieldRule(name,meta={},options={}){
    const key=ids(name),kind=fieldKinds[key],type=meta.dataType||'';
    let rule={type:'native'};
    if(['Int','Integer','Long','Double','Currency','Percent','Number'].includes(type)){
        const scale=meta.scale??0,precision=meta.precision||9;
        rule={type:'number',min:0,max:Number('9'.repeat(Math.max(1,precision-scale))+(scale?'.'+'9'.repeat(scale):'')),step:10**-scale,formatter:type==='Currency'?'currency':type==='Percent'?'percent-fixed':'decimal'};
        if(['Max_Capacity','Entitled_Days','Geofence_Radius_Meters','Tardies_Per_Absence','Max_Pin_Failures'].includes(key))rule.min=1;
        if(['Tolerance_Minutes','Absence_Cutoff_Minutes','Max_Lunch_Minutes'].includes(key))rule.max=Math.min(rule.max,1439);
        if(type==='Percent')rule.max=Math.min(rule.max,100);
    }else if(type==='Date')rule={type:'date'};
    else if(type==='TextArea'||type==='LongTextArea')rule={type:'textarea',maxLength:meta.length};
    else if(['String','Text','Email','Phone','Url','URL'].includes(type)||name==='Name')rule={type:'text',maxLength:meta.length||80};
    const semantic=localRule(kind,options.country)||(type==='Email'?rules.email:type==='Phone'?rules.phone:['Url','URL'].includes(type)?rules.url:null);
    if(semantic){const ceiling=rule.max;rule={...rule,...semantic};if(ceiling!=null&&rule.max!=null)rule.max=Math.min(ceiling,rule.max);}
    if(meta.length&&rule.maxLength)rule.maxLength=Math.min(meta.length,rule.maxLength);
    rule={...rule,required:Boolean(meta.required),label:meta.label,...options};
    if(rule.required&&rule.type==='textarea')rule.minLength=Math.max(rule.minLength||0,10);
    return rule;
}

export function inputProps(rule){
    const {type,minLength,maxLength,pattern,min,max,step,formatter}=rule;
    const result={messageWhenValueMissing:required};
    if(type==='native')return result;
    if(type!=='textarea')result.type=type;
    if(minLength!=null)result.minLength=minLength;if(maxLength!=null)result.maxLength=maxLength;
    if(pattern)result.pattern=pattern;
    if(maxLength!=null){const size=msg(length,minLength||0,maxLength);result.messageWhenTooShort=size;result.messageWhenTooLong=size;}
    if(type!=='textarea')Object.assign(result,{messageWhenBadInput:rule.message||format,messageWhenTypeMismatch:rule.message||format,messageWhenPatternMismatch:rule.message||format});
    if(type==='number')Object.assign(result,{min,max,step,formatter,messageWhenRangeUnderflow:msg(range,min,max),messageWhenRangeOverflow:msg(range,min,max),messageWhenStepMismatch:msg(stepError,step)});
    return result;
}

export function normalize(value,rule){return rule.upper&&typeof value==='string'?value.trim().toUpperCase():value;}
export const controlProps={...Object.fromEntries(Object.entries(rules).map(([key,rule])=>[key,inputProps(rule)])),choice:{messageWhenValueMissing:required}};
export function describeInputs(names,metadata={},initial={},requiredNames=[],editing=false,country){
    return names.filter(name=>metadata[name]?.[editing?'updateable':'createable']).map(name=>{const meta=metadata[name],rule=fieldRule(name,meta,{country,required:requiredNames.includes(name)||meta.required});return {name,label:meta.label,value:initial[name],needed:rule.required,area:rule.type==='textarea',input:!['native','textarea'].includes(rule.type),props:inputProps(rule)};});
}
export function readInputs(container,lds={}){const values={...lds};for(const input of container.querySelectorAll('[data-field]')){if(!input.disabled){const raw=input.value;values[input.dataset.field]=blank(raw)?null:input.type==='number'?Number(raw):raw;}}return values;}
export function validFile(file,maximum,extensions){return Boolean(file&&maximum>0&&file.size>0&&file.size<=maximum&&extensions.some(ext=>file.name.toLowerCase().endsWith(ext)));}
function localDay(){const day=new Date();return [day.getFullYear(),String(day.getMonth()+1).padStart(2,'0'),String(day.getDate()).padStart(2,'0')].join('-');}
export function issue(value,rule){
    if(blank(value))return rule.required?required:'';
    const normalized=normalize(value,rule),string=String(normalized);
    if(rule.type==='number'){
        const number=Number(normalized);if(!Number.isFinite(number)||!/^[-+]?(?:\d+(?:\.\d*)?|\.\d+)$/.test(string))return format;
        if(number<rule.min||number>rule.max)return msg(range,rule.min,rule.max);
        if(rule.step && Number(string.split('.')[1]?.replace(/0+$/,'').length||0)>Math.max(0,Math.round(-Math.log10(rule.step))))return msg(stepError,rule.step);
    }else if(rule.type==='date'){
        const stamp=Date.parse(string+'T00:00:00Z');if(!/^\d{4}-\d{2}-\d{2}$/.test(string)||!Number.isFinite(stamp)||new Date(stamp).toISOString().slice(0,10)!==string)return format;
    }else{
        const size=rule.type==='password'?string.length:string.trim().length;
        if(size<(rule.minLength||0)||rule.maxLength!=null&&string.length>rule.maxLength)return msg(length,rule.minLength||0,rule.maxLength);
        if(rule.pattern&&!new RegExp(rule.pattern,'u').test(string))return rule.message||format;
        if(rule.type==='url'){try{const url=new URL(string);if(!url.hostname||!['http:','https:'].includes(url.protocol))return urlError;}catch{return urlError;}}
        if(rule.type==='tel'&&!/\d/.test(string))return phoneError;
        if(rule.message===nameError&&!/\p{L}/u.test(string))return nameError;
    }
    return '';
}

export function recordErrors(values,today=localDay()){
    const errors={};const compare=(low,high,message,numeric=false)=>{const first=values[low],last=values[high];if(!blank(first)&&!blank(last)&&(numeric?Number(last)<Number(first):last<first))errors[high]=message;};
    compare('HR_Start_Date__c','HR_End_Date__c',order);compare('HR_Period_Start__c','HR_Period_End__c',order);compare('HR_End_Date__c','HR_Payment_Date__c',payment);
    compare('HR_Hire_Date__c','HR_Termination_Date__c',order);compare('HR_Assigned_Date__c','HR_Return_Date__c',order);compare('HR_Start_Date__c','HR_Trial_End_Date__c',order);
    compare('HR_Min_Years__c','HR_Max_Years__c',bounds,true);compare('HR_Min_Salary__c','HR_Max_Salary__c',bounds,true);
    if(values.HR_Birth_Date__c&&values.HR_Birth_Date__c>=today)errors.HR_Birth_Date__c=birth;
    if(blank(values.HR_Geo_Location__Latitude__s)!==blank(values.HR_Geo_Location__Longitude__s)){errors[blank(values.HR_Geo_Location__Latitude__s)?'HR_Geo_Location__Latitude__s':'HR_Geo_Location__Longitude__s']=siteError;}
    if(!blank(values.HR_Start_Time__c)&&values.HR_Start_Time__c===values.HR_End_Time__c)errors.HR_End_Time__c=shiftError;
    if(values.HR_Request_Type__c==='Cambio_Telefono_Correo'){const value=values.HR_Proposed_Value__c;errors.HR_Proposed_Value__c=issue(value,{...(String(value||'').includes('@')?rules.email:rules.phone),required:true});}
    if(values.HR_Request_Type__c==='Cambio_Domicilio'&&blank(values.HR_Proposed_Value__c))errors.HR_Proposed_Value__c=required;
    return errors;
}

const selector='lightning-input,lightning-textarea,lightning-input-field,lightning-combobox,lightning-radio-group,lightning-record-picker,lightning-input-location';
export function validateContainer(root,{metadata={},values={},country=values.HR_Country__c||values.HR_Country_Code__c,overrides={},onError,problemFor}={}){
    if(!root)return false;
    const controls=(root.matches?.(selector)?[root]:Array.from(root.querySelectorAll(selector))).filter(control=>!control.disabled&&!control.readOnly&&!control.closest?.('[hidden],.slds-hide'));
    const data={...values},entries=controls.map(control=>{
        const name=control.dataset?.field||control.fieldName||control.name;
        const rule={...fieldRule(name,metadata[name],{country}),...(localRule(control.dataset?.rule,country)||{}),...overrides[name]};
        rule.required=Boolean(control.required||rule.required);if(rule.required&&rule.type==='textarea')rule.minLength=Math.max(10,rule.minLength||0);
        const raw=name&&Object.hasOwn(values,name)?values[name]:control.type==='file'?control.files?.[0]:control.type==='checkbox'?control.checked:control.value;
        const value=normalize(raw,rule);if(name){data[name]=value;if(Object.hasOwn(values,name))values[name]=value;}
        if(value!==raw && control.value===raw)control.value=value;
        return {control,name,rule,value};
    });
    const errors=recordErrors(data);let first,firstMessage;
    for(const {control,name,rule,value} of entries){
        const problem=problemFor?.(control)||errors[name]||issue(value,rule);control.setCustomValidity?.(problem);
        const valid=control.reportValidity?.();
        if((problem||valid===false||control.validity?.valid===false||control.checkValidity?.()===false)&&!first){first=control;firstMessage=rule.label?msg(fieldError,rule.label,problem||format):problem||format;}
    }
    if(first){onError?.(firstMessage);first.focus?.();return false;}return true;
}

export const validation={fieldRule,countrySpecific,rules,inputProps,messages,normalize,issue,recordErrors,validateContainer};

export const foldImport=value=>String(value??'').trim().normalize('NFD').replace(/\p{M}/gu,'').toLowerCase();
export function importIssue(field,value,country){
    const text=String(value??'').trim();if(!text)return field.required?required:'';
    if(field.externalKey||field.referenceMode==='code')return issue(text,rules.code);
    if(field.referenceMode==='id')return /^[A-Za-z0-9]{15}(?:[A-Za-z0-9]{3})?$/.test(text)?'':format;
    const type=field.dataType;
    if(type==='BOOLEAN')return ['true','false','1','0','si','no','yes'].includes(foldImport(text))?'':format;
    if(type==='PICKLIST'||type==='MULTIPICKLIST'){
        const values=type==='MULTIPICKLIST'?text.split(';'):[text],used=new Set();for(const part of values){const key=foldImport(part),options=field.picklistValues.filter(item=>[item.value,item.label].some(choice=>foldImport(choice)===key));if(options.length!==1||used.has(options[0].value))return format;used.add(options[0].value);}return '';
    }
    if(type==='DATE')return issue(text,rules.date);
    if(type==='DATETIME')return !issue(text.slice(0,10),rules.date)&&/^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,3})?(?:Z|[+-](?:0\d|1[0-3]):[0-5]\d|[+-]14:00)$/.test(text)?'':format;
    if(['INTEGER','DOUBLE','CURRENCY','PERCENT'].includes(type)){
        if(!/^[+-]?\d+(?:\.\d+)?$/.test(text))return format;
        const [whole,fraction='']=text.replace(/^[+-]/,'').split('.'),number=Number(text);
        if(!Number.isFinite(number)||fraction.length>field.scale||field.precision>0&&whole.replace(/^0+/,'').length>field.precision-field.scale)return format;
        if(type==='PERCENT'&&(number<0||number>100)||type==='CURRENCY'&&number<0||field.semantic==='Geofence_Radius_Meters'&&number<=0||field.semantic==='Headcount_Budget'&&number<0)return format;
        if(field.apiName.endsWith('__Latitude__s')&&Math.abs(number)>90||field.apiName.endsWith('__Longitude__s')&&Math.abs(number)>180)return format;
        return '';
    }
    if(field.maxLength>0&&text.length>field.maxLength)return msg(length,0,field.maxLength);
    const kind=fieldKinds[field.semantic]||({RFC:'rfc',CP:'postal'})[field.semantic];
    if(regionalKinds.has(kind)&&!country)return !issue(text,rules[kind])||!issue(text,rules.internationalId)?'':format;
    const semantic=localRule(kind,country)||({EMAIL:rules.email,PHONE:rules.phone,URL:rules.url})[type];
    return semantic?issue(text,semantic):'';
}