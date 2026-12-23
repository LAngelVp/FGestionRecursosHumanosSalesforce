public with sharing class HR_BulkImportService {
    private static final Map<String,Schema.SObjectField> EXTERNAL=new Map<String,Schema.SObjectField>{'branches'=>HR_Branch__c.HR_Code__c,'departments'=>HR_Department__c.HR_Code__c,'positions'=>HR_Position__c.HR_Code__c,'employees'=>HR_Employee__c.HR_Employee_Code__c};
    private static final Pattern CODE_PATTERN=Pattern.compile('[A-Za-z0-9_-]{2,40}'),PERSON=Pattern.compile('[\\p{L}\\p{M}][\\p{L}\\p{M} .\'’-]{1,79}'),MAIL_PATTERN=Pattern.compile('[^\\s@]+@[^\\s@]+\\.[^\\s@]{2,}'),RFC=Pattern.compile('[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}');
    private static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_CORE_ERR_DATA);}
    private static Integer limitOf(String key){return (Integer)HR_PolicyService.settings('BulkLimits').get(key);}
    private static Set<String> columns(String kind){if(!EXTERNAL.containsKey(kind)){throw invalid();}return new Set<String>(((String)HR_PolicyService.settings('BulkSchemas').get(kind)).split(','));}
    @AuraEnabled(cacheable=true) public static Map<String,Object> settings(){HR_PolicyService.authorize();return new Map<String,Object>{'schemas'=>HR_PolicyService.settings('BulkSchemas'),'limits'=>HR_PolicyService.settings('BulkLimits')};}
    private class State{public String kind;public Integer total,done,ok,lastStart;public String lastSignature,lastResults;}
    @AuraEnabled public static Id startImport(String kind,Integer total){HR_PolicyService.authorize();columns(kind);if(total==null||total<1||total>limitOf('rows')){throw invalid();}State state=new State();state.kind=kind;state.total=total;state.done=0;state.ok=0;
        HR_Import_Run__c run=new HR_Import_Run__c(HR_State__c=JSON.serialize(state));HR_Operations.save(run,System.Label.HR_CORE_ERR_DATA);return run.Id;}
    @AuraEnabled public static List<Map<String,Object>> preview(String kind,String payload){return previewPlanned(kind,payload,null);}
    @AuraEnabled public static List<Map<String,Object>> previewPlanned(String kind,String payload,List<String> plannedManagers){HR_PolicyService.authorize();if(plannedManagers!=null&&plannedManagers.size()>limitOf('batch')){throw invalid();}return evaluate(kind,decode(payload),null,0,plannedManagers==null?new Set<String>():new Set<String>(plannedManagers));}
    @AuraEnabled public static List<Map<String,Object>> applyBatch(Id runId,Integer startAt,String payload){
        HR_PolicyService.authorize();List<Map<String,String>> data=decode(payload);List<SObject> runs=HR_DynamicSelector.lockRows('BulkRun',new Map<String,Object>{'run'=>runId,'actor'=>UserInfo.getUserId()});if(runs.size()!=1){throw invalid();}
        State state=(State)JSON.deserialize(((HR_Import_Run__c)runs[0]).HR_State__c,State.class);String signature=EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(payload)));
        if(startAt!=null&&state.lastStart==startAt&&state.lastSignature==signature){List<Map<String,Object>> prior=new List<Map<String,Object>>();for(Object item:(List<Object>)JSON.deserializeUntyped(state.lastResults)){prior.add((Map<String,Object>)item);}return prior;}
        if(startAt==null||state.done!=startAt||startAt+data.size()>state.total){throw invalid();}
        Savepoint checkpoint=Database.setSavepoint();try{
            List<Map<String,Object>> results=evaluate(state.kind,data,runId,startAt,new Set<String>());state.lastResults=JSON.serialize(results);state.lastStart=startAt;state.lastSignature=signature;state.done+=data.size();for(Map<String,Object> row:results){if((Boolean)row.get('ok')){state.ok++;}}
            HR_Operations.save(new HR_Import_Run__c(Id=runId,HR_State__c=JSON.serialize(state)),System.Label.HR_CORE_ERR_DATA);
            if(state.done==state.total){HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=HR_Import_Run__c.SObjectType.getDescribe().getName(),HR_Record_Id__c=runId,HR_Action__c=HR_ConfigService.getText('AuditCreate'),HR_Timestamp__c=System.now(),HR_Executed_By__c=UserInfo.getUserId(),HR_Field_Changes_JSON__c=JSON.serialize(new Map<String,Object>{'kind'=>state.kind,'total'=>state.total,'accepted'=>state.ok,'rejected'=>state.total-state.ok}))});}
            return results;
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
    }
    private static List<Map<String,String>> decode(String payload){if(String.isBlank(payload)||payload.length()>limitOf('pageBytes')){throw invalid();}
        try{List<Map<String,String>> rows=(List<Map<String,String>>)JSON.deserialize(payload,List<Map<String,String>>.class);if(rows==null||rows.isEmpty()||rows.size()>limitOf('batch')){throw invalid();}return rows;}catch(JSONException malformed){throw invalid();}}
    private static String value(Map<String,String> row,String key){String raw=row.get(key);return String.isBlank(raw)?'':raw.trim();}
    private static Map<String,SObject> resolve(String plan,Set<String> keys,Schema.SObjectField code){Map<String,SObject> found=new Map<String,SObject>();if(!keys.isEmpty()){for(SObject item:HR_ServiceRequestService.window(plan,new Map<String,Object>{'keys'=>keys})){found.put(String.valueOf(item.get(code)).toUpperCase(),item);}}return found;}
    private class Refs {Map<String,SObject> branch,department,position,manager,emails,taxes;Set<String> planned,invalidManagers=new Set<String>(),usedMail=new Set<String>(),usedTax=new Set<String>();}
    private static void employeeRefs(Refs refs,List<Map<String,String>> rows,Set<String> codes){
        Set<String> emails=new Set<String>(),taxes=new Set<String>();for(Map<String,String> row:rows){if(row!=null){emails.add(value(row,'email'));taxes.add(value(row,'tax'));}}emails.remove('');taxes.remove('');
        refs.emails=resolve('BulkEmployeeEmails',emails,HR_Employee__c.HR_Email__c);refs.taxes=resolve('BulkEmployeeTax',taxes,HR_Employee__c.HR_Tax_ID__c);
        if(refs.manager.isEmpty()){return;}Map<String,SObject> existing=resolve('BulkManagers',codes,HR_Employee__c.HR_Employee_Code__c);Map<Id,Id> changes=new Map<Id,Id>(),parents=new Map<Id,Id>();
        for(Map<String,String> row:rows){if(row==null){continue;}SObject person=existing.get(value(row,'code').toUpperCase()),manager=refs.manager.get(value(row,'manager').toUpperCase());if(person!=null&&manager!=null){changes.put(person.Id,manager.Id);}}
        Set<Id> frontier=new Set<Id>(changes.values());Integer depth=0,maximum=HR_PayrollData.amount('MaxHierarchyDepth');
        while(!frontier.isEmpty()&&depth++<=maximum){List<SObject> nextRows=HR_DynamicSelector.executeQuery('AckAncestors',new Map<String,Object>{'ids'=>frontier});frontier=new Set<Id>();for(SObject item:nextRows){Id parent=changes.containsKey(item.Id)?changes.get(item.Id):((HR_Employee__c)item).HR_Manager__c;parents.put(item.Id,parent);if(parent!=null){frontier.add(parent);}}frontier.removeAll(parents.keySet());}
        for(String code:existing.keySet()){Id child=existing.get(code).Id;if(!changes.containsKey(child)){continue;}Set<Id> chain=new Set<Id>{child};Id current=changes.get(child);while(current!=null){if(!chain.add(current)||!parents.containsKey(current)||chain.size()>maximum+1){refs.invalidManagers.add(code);break;}current=parents.get(current);}}
    }
    private static List<Map<String,Object>> evaluate(String kind,List<Map<String,String>> rows,Id runId,Integer startAt,Set<String> planned){
        Set<String> fields=columns(kind);Map<String,Set<String>> wanted=new Map<String,Set<String>>();for(String key:new List<String>{'branch','department','position','manager','code'}){wanted.put(key,new Set<String>());}
        for(Map<String,String> row:rows){if(row!=null){for(String key:wanted.keySet()){String code=value(row,key).toUpperCase();if(CODE_PATTERN.matcher(code).matches()){wanted.get(key).add(code);}}}}
        Refs refs=new Refs();refs.planned=planned;refs.branch=resolve('BulkBranches',wanted.get('branch'),HR_Branch__c.HR_Code__c);refs.department=resolve('BulkDepartments',wanted.get('department'),HR_Department__c.HR_Code__c);refs.position=resolve('BulkPositions',wanted.get('position'),HR_Position__c.HR_Code__c);refs.manager=resolve('BulkManagers',wanted.get('manager'),HR_Employee__c.HR_Employee_Code__c);
        if(kind=='employees'){employeeRefs(refs,rows,wanted.get('code'));}
        Set<String> seen=new Set<String>(),markers=new Set<String>();if(runId!=null){for(String code:wanted.get('code')){markers.add(HR_Operations.key(runId,code));}if(!markers.isEmpty()){for(SObject item:HR_ServiceRequestService.window('BulkCodes',new Map<String,Object>{'keys'=>markers})){seen.add(((HR_Import_Code__c)item).HR_Key__c.substringAfter(':'));}}}
        List<Map<String,Object>> output=new List<Map<String,Object>>();List<Integer> indices=new List<Integer>();List<SObject> writes;
        if(kind=='branches'){writes=new List<HR_Branch__c>();}else if(kind=='departments'){writes=new List<HR_Department__c>();}else if(kind=='positions'){writes=new List<HR_Position__c>();}else{writes=new List<HR_Employee__c>();}
        List<SObject> claims=new List<SObject>();for(Integer index=0;index<rows.size();index++){Map<String,String> row=rows[index];Map<String,Object> result=new Map<String,Object>{'line'=>startAt+index+2,'ok'=>false,'error'=>null};output.add(result);
            try{if(row==null||!fields.containsAll(row.keySet())){throw invalid();}String code=value(row,'code').toUpperCase();if(!CODE_PATTERN.matcher(code).matches()){throw HR_Operations.problem(System.Label.HR_UX_ERR_CODE);}if(!seen.add(code)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}
                if(runId!=null){claims.add(new HR_Import_Code__c(HR_Run__c=runId,HR_Key__c=HR_Operations.key(runId,code)));}SObject record=build(kind,code,row,refs);writes.add(record);indices.add(index);result.put('ok',true);
            }catch(AuraHandledException rejected){result.put('error',rejected.getMessage());}}
        if(runId!=null){if(!claims.isEmpty()){HR_Operations.saveAll(claims,System.Label.HR_CORE_ERR_DATA);}if(!writes.isEmpty()){
            List<Database.UpsertResult> results=Database.upsert(writes,EXTERNAL.get(kind),false,AccessLevel.USER_MODE);for(Integer index=0;index<results.size();index++){if(!results[index].isSuccess()){Map<String,Object> result=output[indices[index]];result.put('ok',false);result.put('error',results[index].getErrors()[0].getStatusCode()==StatusCode.DUPLICATE_VALUE?System.Label.HR_CORE_ERR_DUPLICATE:System.Label.HR_CORE_ERR_DATA);}}}}
        return output;
    }
    private static SObject build(String kind,String code,Map<String,String> row,Refs refs){
        String name=value(row,'name');if(kind!='employees'&&(String.isBlank(name)||name.length()>80)){throw HR_Operations.problem(System.Label.HR_UX_ERR_REQUIRED);}
        if(kind=='branches'){String country=value(row,'country').toUpperCase();if(!Pattern.matches('[A-Z]{2}',country)){throw invalid();}return new HR_Branch__c(Name=name,HR_Code__c=code,HR_Country__c=country);}
        HR_Branch__c branch=(HR_Branch__c)refs.branch.get(value(row,'branch').toUpperCase());HR_Department__c dept=(HR_Department__c)refs.department.get(value(row,'department').toUpperCase());
        if(kind=='departments'){if(branch==null){throw HR_Operations.problem(System.Label.HR_ORG_ERR_IMPORT_PARENT);}return new HR_Department__c(Name=name,HR_Code__c=code,HR_Branch__c=branch.Id);}
        if(kind=='positions'){if(dept==null){throw HR_Operations.problem(System.Label.HR_ORG_ERR_IMPORT_PARENT);}return new HR_Position__c(Name=name,HR_Code__c=code,HR_Department__c=dept.Id);}
        HR_Position__c job=(HR_Position__c)refs.position.get(value(row,'position').toUpperCase());String boss=value(row,'manager').toUpperCase();SObject manager=refs.manager.get(boss);
        if(branch==null||dept==null||job==null||dept.HR_Branch__c!=branch.Id||job.HR_Department__c!=dept.Id||(!String.isBlank(boss)&&((manager==null&&!refs.planned.contains(boss))||boss==code))){throw HR_Operations.problem(System.Label.HR_ORG_ERR_IMPORT_PARENT);}
        String first=value(row,'first'),last=value(row,'last'),mail=value(row,'email'),tax=value(row,'tax').toUpperCase(),dateText=value(row,'hired');
        if(!PERSON.matcher(first).matches()||!PERSON.matcher(last).matches()){throw HR_Operations.problem(System.Label.HR_UX_ERR_NAME);}if(mail.length()>HR_Employee__c.HR_Email__c.getDescribe().getLength()||!MAIL_PATTERN.matcher(mail).matches()){throw HR_Operations.problem(System.Label.HR_UX_ERR_EMAIL);}
        String nation=String.isBlank(branch.HR_Country__c)?HR_VacationRuleService.primary():branch.HR_Country__c;
        if(tax.length()>HR_Employee__c.HR_Tax_ID__c.getDescribe().getLength()||!(nation=='MX'?RFC.matcher(tax).matches():Pattern.matches('[A-Z0-9]+(?:[ -][A-Z0-9]+)*',tax))){throw HR_Operations.problem(System.Label.HR_UX_ERR_FORMAT);}
        Date hired;try{hired=Date.valueOf(dateText);if(String.valueOf(hired)!=dateText){throw invalid();}}catch(Exception malformed){throw HR_Operations.problem(System.Label.HR_UX_ERR_FORMAT);}
        if(refs.invalidManagers.contains(code)){throw HR_Operations.problem(System.Label.HR_ORG_ERR_IMPORT_PARENT);}String emailKey=mail.toUpperCase();
        HR_Employee__c mailOwner=(HR_Employee__c)refs.emails.get(emailKey),taxOwner=(HR_Employee__c)refs.taxes.get(tax);
        if((mailOwner!=null&&mailOwner.HR_Employee_Code__c!=code)||(taxOwner!=null&&taxOwner.HR_Employee_Code__c!=code)||refs.usedMail.contains(emailKey)||refs.usedTax.contains(tax)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}refs.usedMail.add(emailKey);refs.usedTax.add(tax);
        HR_Employee__c employee=new HR_Employee__c(HR_Employee_Code__c=code,HR_First_Name__c=first,HR_Last_Name__c=last,HR_Email__c=mail,HR_Tax_ID__c=tax,HR_Hire_Date__c=hired,HR_Branch__c=branch.Id,HR_Department__c=dept.Id,HR_Position__c=job.Id);
        if(manager!=null){employee.HR_Manager__c=manager.Id;}return employee;
    }
}