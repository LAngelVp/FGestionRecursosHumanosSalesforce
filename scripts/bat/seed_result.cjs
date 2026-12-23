const fs = require('node:fs');

function summarize(envelope) {
    const result = envelope.result || envelope.data || {};
    const logs = typeof result.logs === 'string' ? result.logs : '';
    const marker = /\|USER_DEBUG\|\[\d+\]\|(?:DEBUG|INFO)\|RH6_ACCEPTED_(CREATED|UNCHANGED)(?:\r?$)/m.exec(logs);
    if(envelope.status===0 && result.compiled===true && result.success===true && /\|USER_DEBUG\|\[\d+\]\|INFO\|RH7_ACCEPTED_POLICY\r?$/m.test(logs))return {ok:true,text:'Presentacion verificada; politica base creada.'};
    if (envelope.status === 0 && result.compiled === true && result.success === true && marker) {
        return {ok:true, text:marker[1] === 'CREATED' ? 'Presentacion creada y verificada.' : 'Presentacion verificada sin escrituras.'};
    }
    const evidence = JSON.stringify(envelope);
    const diagnostics = Array.isArray(result.diagnostic) ? result.diagnostic : [];
    const stages = [...logs.matchAll(/\|(?:DEBUG|INFO)\|RH6_STAGE_(PREFLIGHT|STRUCTURE|EMPLOYEES|CONTRACTS|LEAVES|RECRUITMENT|TALENT|MEDIA|VERIFY)\b/g)];
    const causes = ['DUPLICATE_VALUE','INVALID_CROSS_REFERENCE_KEY','INSUFFICIENT_ACCESS','FIELD_CUSTOM_VALIDATION_EXCEPTION','CANNOT_INSERT_UPDATE_ACTIVATE_ENTITY','STRING_TOO_LONG','UNABLE_TO_LOCK_ROW','LIMIT_EXCEEDED','ApexCodeCompileError','ApexCodeExecutionError','ApexExecCompileException','ApexExecRuntimeException','NullPointerException','ListException','QueryException','DmlException','HR_Exception','AuraHandledException'];
    const facts = causes.filter(value => evidence.includes(value));
    const block=/\|(?:DEBUG|INFO)\|RH6_BLOCK_(LEGACY_DEMO_IDENTITY|OCCUPIED_IDENTITY|UNITS|JOBS|STAFF|SHIFTS|COURSES|VACANCIES|CANDIDATES|PERIOD|PIN_CONFIG|PIN_KEY_MISSING|PIN_OWNER_MISMATCH|PIN_ROUTE_MISMATCH|PIN_CONTROLS_MISSING)\b/.exec(logs);
    if(block)facts.push('bloqueo '+block[1]);
    if (stages.length) facts.push('etapa '+stages[stages.length-1][1]);
    for (const diagnostic of diagnostics) {
        const line = Number(diagnostic.lineNumber);
        if (Number.isInteger(line) && line > 0) facts.push('linea '+line);
    }
    for (const hit of evidence.matchAll(/(?:AnonymousBlock|Class\.HR_[\w.]+):\s*line\s+(\d+)/gi)) facts.push(hit[0]);
    for (const hit of evidence.matchAll(/(?:line|linea|l[ií]nea)\s*[: ]\s*(\d+)(?:\s*[,;]\s*(?:col(?:umn)?|columna)\s*[: ]\s*(\d+))?/gi)) facts.push('linea '+hit[1]+(hit[2]?', columna '+hit[2]:''));
    if (result.success === true && !marker) facts.push('ejecucion correcta sin marcador verificable');
    if (result.compiled === false) facts.push('no compilado');
    if (envelope.name && /^[A-Za-z]{2,60}$/.test(envelope.name)) facts.push(envelope.name);
    return {ok:false,text:'Seed no completado. '+([...new Set(facts)].slice(0,12).join('; ') || 'Sin diagnostico verificable.')};
}

if (require.main === module) {
    try {const envelope=JSON.parse(fs.readFileSync(0,'utf8'));
        if(process.argv[2]==='--ack-history'){
            const result=envelope.result,markers=[...String(result?.logs||'').matchAll(/\|USER_DEBUG\|\[\d+\]\|INFO\|HR10_ARCHIVE_COUNT=(\d+);COMPLETE=(true|false)\r?$/gm)];
            if(envelope.status!==0||result?.compiled!==true||result.success!==true||markers.length!==1)throw Error();
            console.log(`Acuses historicos visibles: ${markers[0][2]==='true'?'':'al menos '}${markers[0][1]}. Sin escrituras.`);
        }else if(process.argv[2]==='--ack-admins'){
            const result=envelope.result;if(envelope.status!==0||result?.compiled!==true||result.success!==true||!/^.*\|USER_DEBUG\|\[\d+\]\|INFO\|HR10_ADMINS_VERIFIED\r?$/m.test(result.logs||''))throw Error();console.log('Grupo de cumplimiento verificado.');
        }else{const result=summarize(envelope);console.log(result.text);process.exitCode=result.ok?0:1;}}
    catch {console.error('Seed no completado. Respuesta no verificable.');process.exitCode=1;}
}
module.exports = {summarize};