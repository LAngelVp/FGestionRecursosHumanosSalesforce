export function readCsv(engine,source,headers,limit,invalid){
    const text=source.replace(/^\uFEFF/,'');
    if(text.includes('\0')||text.split(/\r?\n/,1)[0].replace(/"/g,'')!==headers.join(','))throw Error(invalid);
    const book=engine.read(text,{type:'string',raw:true,FS:',',cellFormula:false,cellDates:false});
    const cells=engine.utils.sheet_to_json(book.Sheets[book.SheetNames[0]],{header:1,raw:true,defval:'',blankrows:false});
    if(book.SheetNames.length!==1||cells.length<2||cells.length-1>limit||cells[0].length!==headers.length||headers.some((name,index)=>name!==cells[0][index]))throw Error(invalid);
    return cells.slice(1).map((row,index)=>({line:index+2,values:Object.fromEntries(headers.map((name,column)=>[name,String(row[column]??'').trim()])),invalid:''}));
}
export function planRows(entries,kind,validation,labels,batchSize){
    const byCode=new Map(),children=new Map(),ready=[],batches=[],invalid=[],scheduled=new Set(),emails=new Set(),taxIds=new Set();
    for(const entry of entries){const row=entry.values,code=row.code.toUpperCase();
        entry.invalid=Object.entries(row).some(([field,value])=>field!=='manager'&&!value)?validation.messages.required:'';
        for(const [field,rule] of Object.entries({code:'code',branch:'code',department:'code',position:'code',manager:'code',first:'person',last:'person',email:'email',hired:'date',country:'country'})){
            if(!entry.invalid&&row[field])entry.invalid=validation.issue(row[field],validation.rules[rule]);}
        if(!entry.invalid&&row.tax&&validation.issue(row.tax,validation.rules.rfc)&&validation.issue(row.tax,validation.rules.internationalId))entry.invalid=validation.messages.format;
        if(kind==='employees'&&!entry.invalid){const email=row.email.toLowerCase(),tax=row.tax.toUpperCase();if(emails.has(email)||taxIds.has(tax))entry.invalid=labels.duplicate;else{emails.add(email);taxIds.add(tax);}}
        if(byCode.has(code))entry.invalid=labels.duplicate;else byCode.set(code,entry);
        entry.code=code;entry.boss=kind==='employees'?row.manager?.toUpperCase():'';
    }
    for(const entry of entries){if(entry.invalid){invalid.push(entry);continue;}
        if(entry.boss&&byCode.has(entry.boss)){
            if(!children.has(entry.boss))children.set(entry.boss,[]);children.get(entry.boss).push(entry);
        }else ready.push(entry);
    }
    let level=ready;while(level.length){const next=[];for(let start=0;start<level.length;start+=batchSize)batches.push(level.slice(start,start+batchSize));
        for(const entry of level){scheduled.add(entry);next.push(...(children.get(entry.code)||[]));}level=next;}
    for(const entry of entries){if(!entry.invalid&&!scheduled.has(entry)){entry.invalid=labels.parent;invalid.push(entry);}}
    for(let start=0;start<invalid.length;start+=batchSize)batches.push(invalid.slice(start,start+batchSize));return batches;
}
function csvCell(value){
    let text=String(value??'');
    if(typeof value==='string'&&/^(?:[\t\r\n]|\s*[=+@\-\uFF1D\uFF0B\uFF20\uFF0D])/.test(text))text="'"+text;
    return /[",\r\n]/.test(text)?'"'+text.replace(/"/g,'""')+'"':text;
}
export function csvOutput(rows){return '\uFEFF'+rows.map(row=>row.map(csvCell).join(',')).join('\r\n');}