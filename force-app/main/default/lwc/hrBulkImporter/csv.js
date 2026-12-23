import {foldImport,importIssue,recordErrors} from 'c/hrEnterpriseUi';

export function readCsv(engine,source,limits,invalid){
    const text=source.replace(/^\uFEFF/,'');
    if(!text.trim()||text.includes('\0'))throw Error(invalid);
    const book=engine.read(text,{type:'string',raw:true,cellFormula:false,cellDates:false,sheetRows:limits.rows+2});
    const cells=engine.utils.sheet_to_json(book.Sheets[book.SheetNames[0]],{header:1,raw:true,defval:'',blankrows:false});
    if(book.SheetNames.length!==1||cells.length<2||cells.length-1>limits.rows)throw Error(invalid);
    const headers=cells[0].map(value=>String(value).trim());if(!headers.length||headers.length>limits.columns||headers.some(name=>!name||name.length>limits.headerLength)||new Set(headers.map(foldImport)).size!==headers.length)throw Error(invalid);
    const entries=cells.slice(1).map((row,index)=>({line:index+2,values:Object.fromEntries(headers.map((name,column)=>[name,String(row[column]??'').trim()]))}));return {headers,entries};
}
export function autoMap(headers,fields){
    const result=Object.create(null);for(const header of headers){const key=foldImport(header);let best=0,winner='';
        for(const field of fields){const rank=[field.apiName,field.qualifiedName].filter(Boolean).some(value=>foldImport(value)===key)?3:foldImport(field.label)===key?2:field.aliases.some(value=>foldImport(value)===key)?1:0;
            if(rank>best){best=rank;winner=field.apiName;}else if(rank>0&&rank===best){winner='';}}
        result[header]=winner;
    }return result;
}
export function templateHeaders(fields,onlyRequired){const labels=fields.map(field=>field.label),matched=autoMap(labels,fields);return fields.filter(field=>!onlyRequired||field.required).map(field=>matched[field.label]===field.apiName?field.label:field.apiName);}
export function mappingState(fields,mapping){const counts=new Map();for(const name of Object.values(mapping)){if(name)counts.set(name,(counts.get(name)||0)+1);}const missing=fields.filter(field=>field.required&&!counts.has(field.apiName));return {missing,counts,duplicate:[...counts.values()].some(count=>count>1)};}
export function sentValues(entry,mapping){return entry.invalid?{}:Object.fromEntries(Object.keys(mapping).filter(key=>mapping[key]&&entry.values[key]).map(key=>[key,entry.values[key]]));}
export function planRows(entries,fields,mapping,hierarchyField,labels,limits){
    const byCode=new Map(),children=new Map(),ready=[],batches=[],invalid=[],scheduled=new Set(),emails=new Set(),taxIds=new Set();
    const column=new Map(Object.entries(mapping).filter(([,target])=>target).map(([header,target])=>[target,header]));const external=fields.find(field=>field.externalKey).apiName;
    for(const entry of entries){const row=Object.fromEntries(fields.map(field=>[field.apiName,column.has(field.apiName)?entry.values[column.get(field.apiName)]||'':''])),code=row[external].toUpperCase();
        entry.invalid='';for(const field of fields){entry.invalid=importIssue(field,row[field.apiName],row.HR_Country__c)||'';if(entry.invalid)break;}
        if(!entry.invalid){const cross=recordErrors(row);entry.invalid=Object.values(cross).find(Boolean)||'';}
        if(!entry.invalid&&row.HR_Email__c&&row.HR_Tax_ID__c){const email=row.HR_Email__c.toLowerCase(),tax=row.HR_Tax_ID__c.toUpperCase();if(emails.has(email)||taxIds.has(tax))entry.invalid=labels.duplicate;else{emails.add(email);taxIds.add(tax);}}
        if(byCode.has(code))entry.invalid=labels.duplicate;else byCode.set(code,entry);
        entry.code=code;entry.boss=hierarchyField?row[hierarchyField]?.toUpperCase():'';entry.bytes=new Blob([JSON.stringify(sentValues(entry,mapping))]).size;
        if(entry.bytes+2>limits.pageBytes){entry.invalid=labels.invalid;entry.bytes=2;}
    }
    for(const entry of entries){if(entry.invalid){invalid.push(entry);continue;}
        if(entry.boss&&byCode.has(entry.boss)){
            if(!children.has(entry.boss))children.set(entry.boss,[]);children.get(entry.boss).push(entry);
        }else ready.push(entry);
    }
    function partition(level){let part=[],bytes=2;for(const entry of level){if(part.length&&(part.length>=limits.batch||bytes+entry.bytes+1>limits.pageBytes)){batches.push(part);part=[];bytes=2;}part.push(entry);bytes+=entry.bytes+1;}if(part.length)batches.push(part);}
    let level=ready;while(level.length){const next=[];partition(level);
        for(const entry of level){scheduled.add(entry);next.push(...(children.get(entry.code)||[]));}level=next;}
    for(const entry of entries){if(!entry.invalid&&!scheduled.has(entry)){entry.invalid=labels.parent;invalid.push(entry);}}
    partition(invalid);return batches;
}
function csvCell(value){
    let text=String(value??'');
    if(typeof value==='string'&&/^(?:[\t\r\n]|\s*[=+@\-\uFF1D\uFF0B\uFF20\uFF0D])/.test(text))text="'"+text;
    return /[",\r\n]/.test(text)?'"'+text.replace(/"/g,'""')+'"':text;
}
export function csvOutput(rows){return '\uFEFF'+rows.map(row=>row.map(csvCell).join(',')).join('\r\n');}