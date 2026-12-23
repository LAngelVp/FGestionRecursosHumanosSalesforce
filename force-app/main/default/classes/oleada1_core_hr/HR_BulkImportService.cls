public with sharing class HR_BulkImportService {
    private static final Map<String,String> LEGACY=new Map<String,String>{'branches'=>'branch','departments'=>'department','positions'=>'position','employees'=>'employee'};
    private class State{public String kind,lastSignature,lastResults,mappingSignature;public Integer total,done,ok,lastStart;}
    private static AuraHandledException invalid(){return HR_BulkImportSchema.invalid();}
    private static AuraHandledException parentError(){return HR_Operations.problem(System.Label.HR_ORG_ERR_IMPORT_PARENT);}
    private static Integer limitOf(String key){return (Integer)HR_PolicyService.settings('BulkLimits').get(key);}
    private static String singular(String key){return LEGACY.containsKey(key)?LEGACY.get(key):key;}
    private static String value(Map<String,String> row,String key){String text=row==null?null:row.get(key);return String.isBlank(text)?'':text.trim();}
    private static String digest(String text){return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(text)));}
    @AuraEnabled(cacheable=true) public static Map<String,Object> getEntitySchema(String entityKey){return HR_BulkImportSchema.get(entityKey).describe();}
    @AuraEnabled(cacheable=true) public static Map<String,Object> settings(){HR_PolicyService.authorize();return new Map<String,Object>{'schemas'=>HR_PolicyService.settings('BulkSchemas'),'limits'=>HR_PolicyService.settings('BulkLimits')};}
    @AuraEnabled public static Id startImport(String kind,Integer total){
        HR_BulkImportSchema.Entity entity=HR_BulkImportSchema.get(singular(kind));if(total==null||total<1||total>limitOf('rows')){throw invalid();}
        State state=new State();state.kind=entity.key;state.total=total;state.done=0;state.ok=0;HR_Import_Run__c run=new HR_Import_Run__c(HR_State__c=JSON.serialize(state));HR_Operations.save(run,System.Label.HR_CORE_ERR_DATA);return run.Id;
    }
    private static Map<String,String> legacyMap(HR_BulkImportSchema.Entity entity){String plural;for(String old:LEGACY.keySet()){if(LEGACY.get(old)==entity.key){plural=old;break;}}
        return entity.suggest(((String)HR_PolicyService.settings('BulkSchemas').get(plural)).split(','));}
    @AuraEnabled public static List<Map<String,Object>> preview(String kind,String payload){return previewPlanned(kind,payload,null);}
    @AuraEnabled public static List<Map<String,Object>> previewPlanned(String kind,String payload,List<String> plannedManagers){HR_BulkImportSchema.Entity entity=HR_BulkImportSchema.get(singular(kind));return prevalidateBatch(entity.key,legacyMap(entity),payload,plannedManagers);}
    @AuraEnabled public static List<Map<String,Object>> prevalidateBatch(String entityKey,Map<String,String> columnMapping,String payload,List<String> plannedParents){
        HR_BulkImportSchema.Entity entity=HR_BulkImportSchema.get(entityKey);if(plannedParents!=null&&plannedParents.size()>limitOf('batch')){throw invalid();}
        try{return evaluate(entity,columnMapping,decode(payload),null,0,plannedParents==null?new Set<String>():new Set<String>(plannedParents));}
        catch(AuraHandledException rejected){throw rejected;}catch(Exception hidden){throw invalid();}
    }
    @AuraEnabled public static List<Map<String,Object>> applyBatch(Id runId,Integer startAt,String payload){return persistBatch(runId,startAt,null,payload,true);}
    @AuraEnabled public static List<Map<String,Object>> commitBatch(Id runId,Integer startAt,Map<String,String> columnMapping,String payload){return persistBatch(runId,startAt,columnMapping,payload,false);}
    private static List<Map<String,Object>> persistBatch(Id runId,Integer startAt,Map<String,String> supplied,String payload,Boolean legacy){
        HR_PolicyService.authorize();List<Map<String,String>> rows=decode(payload);List<SObject> runs=HR_DynamicSelector.lockRows('BulkRun',new Map<String,Object>{'run'=>runId,'actor'=>UserInfo.getUserId()});if(runs.size()!=1){throw invalid();}
        State state=(State)JSON.deserialize(((HR_Import_Run__c)runs[0]).HR_State__c,State.class);HR_BulkImportSchema.Entity entity=HR_BulkImportSchema.get(singular(state.kind));Map<String,String> mapping=legacy?legacyMap(entity):supplied;
        entity.mapColumns(mapping);List<String> headers=new List<String>(mapping.keySet());headers.sort();List<List<String>> pairs=new List<List<String>>();for(String header:headers){pairs.add(new List<String>{header,mapping.get(header)});}String layout=digest(JSON.serialize(pairs)),signature=digest(payload);
        if(state.mappingSignature!=null&&layout!=state.mappingSignature){throw invalid();}if(state.done>0&&state.mappingSignature==null&&!legacy){throw invalid();}
        if(startAt!=null&&state.lastStart==startAt&&state.lastSignature==signature){List<Map<String,Object>> prior=new List<Map<String,Object>>();for(Object item:(List<Object>)JSON.deserializeUntyped(state.lastResults)){prior.add((Map<String,Object>)item);}return prior;}
        if(startAt==null||state.done!=startAt||startAt+rows.size()>state.total){throw invalid();}Savepoint checkpoint=Database.setSavepoint();
        try{List<Map<String,Object>> results=evaluate(entity,mapping,rows,runId,startAt,new Set<String>());state.mappingSignature=layout;state.lastResults=JSON.serialize(results);state.lastStart=startAt;state.lastSignature=signature;state.done+=rows.size();
            for(Map<String,Object> row:results){if((Boolean)row.get('ok')){state.ok++;}}HR_Operations.save(new HR_Import_Run__c(Id=runId,HR_State__c=JSON.serialize(state)),System.Label.HR_CORE_ERR_DATA);
            if(state.done==state.total){HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=HR_Import_Run__c.SObjectType.getDescribe().getName(),HR_Record_Id__c=runId,HR_Action__c=HR_ConfigService.getText('AuditCreate'),HR_Timestamp__c=System.now(),HR_Executed_By__c=UserInfo.getUserId(),HR_Field_Changes_JSON__c=JSON.serialize(new Map<String,Object>{'kind'=>entity.key,'total'=>state.total,'accepted'=>state.ok,'rejected'=>state.total-state.ok}))});}return results;
        }catch(Exception failure){Database.rollback(checkpoint);throw invalid();}finally{Database.releaseSavepoint(checkpoint);}
    }
    private static List<Map<String,String>> decode(String payload){if(String.isBlank(payload)||payload.length()>limitOf('pageBytes')||Blob.valueOf(payload).size()>limitOf('pageBytes')){throw invalid();}
        try{List<Map<String,String>> rows=(List<Map<String,String>>)JSON.deserialize(payload,List<Map<String,String>>.class);if(rows==null||rows.isEmpty()||rows.size()>limitOf('batch')){throw invalid();}return rows;}catch(JSONException malformed){throw invalid();}}

    private class Batch {
        HR_BulkImportSchema.Entity entity;List<Map<String,String>> rows=new List<Map<String,String>>();Map<String,Set<String>> wanted=new Map<String,Set<String>>();Map<String,Map<String,SObject>> indexes=new Map<String,Map<String,SObject>>();
        Map<Schema.SObjectType,Set<Id>> otherIds=new Map<Schema.SObjectType,Set<Id>>();Set<Id> visibleIds=new Set<Id>();Set<String> emails=new Set<String>(),taxes=new Set<String>(),claimedMail=new Set<String>(),claimedTax=new Set<String>();
        Map<String,SObject> mailOwners,taxOwners;String linkField,treePlan;Boolean hierarchy=false;Set<String> planned,invalidLinks=new Set<String>();List<SObject> tree;
        Map<String,Set<String>> edges=new Map<String,Set<String>>();Map<String,Integer> heights=new Map<String,Integer>();Integer maxDepth=HR_PayrollData.amount('MaxHierarchyDepth');
    }
    private static void collect(Batch batch,Map<String,String> input,Map<String,HR_BulkImportSchema.Field> mapped,Set<String> headers){
        if(input==null||!headers.containsAll(input.keySet())){batch.rows.add(null);return;}Map<String,String> row=new Map<String,String>();for(String header:mapped.keySet()){
            String text=value(input,header);if(text==''){continue;}HR_BulkImportSchema.Field field=mapped.get(header);row.put(field.apiName,text);
            if(field.target!=null){if(field.referenceMode=='code'){if(HR_BulkImportSchema.validCode(text)){batch.wanted.get(field.referenceEntity).add(text.toUpperCase());}}
                else{Id ref=typedId(text,field.target);if(ref!=null){if(!batch.otherIds.containsKey(field.target)){batch.otherIds.put(field.target,new Set<Id>());}batch.otherIds.get(field.target).add(ref);}}}
        }batch.rows.add(row);String code=value(row,batch.entity.externalKey).toUpperCase();if(HR_BulkImportSchema.validCode(code)){batch.wanted.get(batch.entity.key).add(code);}if(batch.linkField!=null&&row.containsKey(batch.linkField)){batch.hierarchy=true;}
        if(batch.entity.key=='employee'){String mail=value(row,'HR_Email__c'),tax=value(row,'HR_Tax_ID__c');if(mail!=''){batch.emails.add(mail.toUpperCase());}if(tax!=''){batch.taxes.add(tax.toUpperCase());}}
    }
    private static Id typedId(String raw,Schema.SObjectType target){try{Id result=(Id)raw;return result.getSObjectType()==target?result:null;}catch(Exception malformed){return null;}}
    private static Map<String,SObject> indexRows(List<SObject> rows,String key){Map<String,SObject> result=new Map<String,SObject>();for(SObject item:rows){String value=(String)item.get(key);if(String.isNotBlank(value)){result.put(value.toUpperCase(),item);}}return result;}
    private static List<SObject> keyed(String plan,Set<String> codes){return codes.isEmpty()?new List<SObject>():HR_ServiceRequestService.window(plan,new Map<String,Object>{'keys'=>codes});}
    private static void loadIndex(Batch batch,String kind){List<String> config=((String)HR_PolicyService.settings('BulkEntities').get(kind)).split(',');List<SObject> rows;
        if(batch.hierarchy&&batch.entity.key==kind){rows=HR_ServiceRequestService.window(batch.treePlan,new Map<String,Object>());batch.tree=rows;}else{rows=keyed(config[0],batch.wanted.get(kind));}batch.indexes.put(kind,indexRows(rows,HR_NamespaceUtil.apiName(config[1])));}
    private static String node(Batch batch,String code){SObject existing=batch.indexes.get(batch.entity.key).get(code);return existing==null?'code:'+code:String.valueOf(existing.Id);}
    private static Integer height(Batch batch,String current,Set<String> visiting){if(batch.heights.containsKey(current)){return batch.heights.get(current);}if(!batch.edges.containsKey(current)||!visiting.add(current)||visiting.size()>batch.maxDepth+1){return batch.maxDepth+2;}
        Integer depth=0;for(String parent:batch.edges.get(current)){depth=Math.max(depth,1+height(batch,parent,visiting));}visiting.remove(current);batch.heights.put(current,depth);return depth;}
    private static void hierarchy(Batch batch){if(!batch.hierarchy){return;}String link=HR_NamespaceUtil.apiName(batch.linkField);
        for(SObject item:batch.tree){Id parent=(Id)item.get(link);batch.edges.put(String.valueOf(item.Id),parent==null?new Set<String>():new Set<String>{String.valueOf(parent)});}
        for(String code:batch.planned){if(HR_BulkImportSchema.validCode(code)&&!batch.edges.containsKey(node(batch,code))){batch.edges.put(node(batch,code),new Set<String>());}}
        for(Map<String,String> row:batch.rows){String code=value(row,batch.entity.externalKey).toUpperCase(),parent=value(row,batch.linkField).toUpperCase();if(!HR_BulkImportSchema.validCode(code)||parent==''){continue;}String child=node(batch,code);if(!batch.edges.containsKey(child)){batch.edges.put(child,new Set<String>());}batch.edges.get(child).add(node(batch,parent));}
        for(Map<String,String> row:batch.rows){String code=value(row,batch.entity.externalKey).toUpperCase();if(value(row,batch.linkField)!=''&&height(batch,node(batch,code),new Set<String>())>batch.maxDepth){batch.invalidLinks.add(code);}}
    }
    private static Batch prepare(HR_BulkImportSchema.Entity entity,Map<String,String> supplied,List<Map<String,String>> rows,Set<String> planned){
        Map<String,HR_BulkImportSchema.Field> mapped=entity.mapColumns(supplied);Batch batch=new Batch();batch.entity=entity;batch.planned=planned;String hierarchyConfig=(String)HR_PolicyService.settings('BulkHierarchy').get(entity.key);
        if(hierarchyConfig!=null){List<String> spec=hierarchyConfig.split(',');batch.linkField=spec[0];batch.treePlan=spec[1];}for(String kind:HR_BulkImportSchema.TYPES.keySet()){batch.wanted.put(kind,new Set<String>());}Set<String> headers=supplied.keySet();for(Map<String,String> row:rows){collect(batch,row,mapped,headers);}
        loadIndex(batch,'branch');loadIndex(batch,'department');loadIndex(batch,'position');loadIndex(batch,'employee');
        for(Schema.SObjectType target:batch.otherIds.keySet()){batch.visibleIds.addAll(new Map<Id,SObject>(HR_DynamicSelector.referenceIds(target,batch.otherIds.get(target))).keySet());}
        batch.mailOwners=indexRows(keyed('BulkEmployeeEmails',batch.emails),HR_Employee__c.HR_Email__c.getDescribe().getName());batch.taxOwners=indexRows(keyed('BulkEmployeeTax',batch.taxes),HR_Employee__c.HR_Tax_ID__c.getDescribe().getName());hierarchy(batch);return batch;
    }
    private static List<SObject> records(String kind){if(kind=='branch'){return new List<HR_Branch__c>();}if(kind=='department'){return new List<HR_Department__c>();}if(kind=='position'){return new List<HR_Position__c>();}return new List<HR_Employee__c>();}
    private static void verifyIdentity(Batch batch,Map<String,String> row,SObject record){String mail=value(row,'HR_Email__c').toUpperCase(),tax=value(row,'HR_Tax_ID__c').toUpperCase(),code=value(row,batch.entity.externalKey).toUpperCase();
        SObject mailOwner=batch.mailOwners.get(mail),taxOwner=batch.taxOwners.get(tax);String key=HR_NamespaceUtil.apiName(batch.entity.externalKey);
        if((mailOwner!=null&&String.valueOf(mailOwner.get(key))!=code)||(taxOwner!=null&&String.valueOf(taxOwner.get(key))!=code)||batch.claimedMail.contains(mail)||batch.claimedTax.contains(tax)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}
        SObject dept=batch.indexes.get('department').get(value(row,'HR_Department__c').toUpperCase()),job=batch.indexes.get('position').get(value(row,'HR_Position__c').toUpperCase());
        if(dept==null||job==null||((HR_Department__c)dept).HR_Branch__c!=record.get(HR_Employee__c.HR_Branch__c)||((HR_Position__c)job).HR_Department__c!=dept.Id){throw parentError();}batch.claimedMail.add(mail);batch.claimedTax.add(tax);
    }
    private static SObject build(Batch batch,Map<String,String> row){if(row==null){throw invalid();}HR_BulkImportSchema.Entity entity=batch.entity;String code=value(row,entity.externalKey).toUpperCase();Boolean updateRow=batch.indexes.get(entity.key).containsKey(code);
        if(batch.invalidLinks.contains(code)){throw parentError();}SObject record=entity.token.newSObject();HR_Branch__c branch=(HR_Branch__c)batch.indexes.get('branch').get(value(row,'HR_Branch__c').toUpperCase());String nation=branch==null?value(row,'HR_Country__c'):branch.HR_Country__c;if(String.isBlank(nation)){nation=HR_VacationRuleService.primary();}
        for(HR_BulkImportSchema.Field field:entity.ordered){String text=value(row,field.apiName);if(text==''){if(field.required){throw HR_Operations.problem(System.Label.HR_UX_ERR_REQUIRED);}continue;}
            if(!(updateRow?field.canUpdate:field.canCreate)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}if(field.target==null){record.put(field.token,HR_BulkImportSchema.scalar(field,text,nation.toUpperCase()));continue;}
            Id parent;if(field.referenceMode=='code'){SObject found=batch.indexes.get(field.referenceEntity).get(text.toUpperCase());if(found==null&&field.apiName==batch.linkField&&batch.planned.contains(text.toUpperCase())){continue;}parent=found?.Id;}
            else{parent=typedId(text,field.target);if(!batch.visibleIds.contains(parent)){throw parentError();}}if(parent==null){throw parentError();}record.put(field.token,parent);
        }
        if(entity.key=='employee'){verifyIdentity(batch,row,record);}return record;
    }
    private static List<Map<String,Object>> evaluate(HR_BulkImportSchema.Entity entity,Map<String,String> mapping,List<Map<String,String>> rows,Id runId,Integer startAt,Set<String> planned){
        Batch batch=prepare(entity,mapping,rows,planned);Set<String> seen=new Set<String>(),markers=new Set<String>();if(runId!=null){for(Map<String,String> row:batch.rows){String code=value(row,entity.externalKey).toUpperCase();if(HR_BulkImportSchema.validCode(code)){markers.add(HR_Operations.key(runId,code));}}
            for(SObject item:keyed('BulkCodes',markers)){seen.add(((HR_Import_Code__c)item).HR_Key__c.substringAfter(':'));}}
        List<Map<String,Object>> output=new List<Map<String,Object>>();List<Integer> indices=new List<Integer>();List<SObject> writes=records(entity.key),claims=new List<SObject>();
        for(Integer index=0;index<batch.rows.size();index++){Map<String,String> row=batch.rows[index];Map<String,Object> result=new Map<String,Object>{'line'=>startAt+index+2,'ok'=>false,'error'=>null};output.add(result);
            try{String code=value(row,entity.externalKey).toUpperCase();if(!HR_BulkImportSchema.validCode(code)){throw HR_Operations.problem(System.Label.HR_UX_ERR_CODE);}if(!seen.add(code)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}if(runId!=null){claims.add(new HR_Import_Code__c(HR_Run__c=runId,HR_Key__c=HR_Operations.key(runId,code)));}
                writes.add(build(batch,row));indices.add(index);result.put('ok',true);
            }catch(AuraHandledException rejected){result.put('error',rejected.getMessage());}catch(Exception hidden){result.put('error',System.Label.HR_CORE_ERR_DATA);}}
        if(runId!=null){if(!claims.isEmpty()){HR_Operations.saveAll(claims,System.Label.HR_CORE_ERR_DATA);}if(!writes.isEmpty()){List<Database.UpsertResult> results=Database.upsert(writes,entity.fields.get(entity.externalKey).token,false,AccessLevel.USER_MODE);
            for(Integer index=0;index<results.size();index++){if(!results[index].isSuccess()){Map<String,Object> row=output[indices[index]];row.put('ok',false);row.put('error',results[index].getErrors()[0].getStatusCode()==StatusCode.DUPLICATE_VALUE?System.Label.HR_CORE_ERR_DUPLICATE:System.Label.HR_CORE_ERR_DATA);}}}}
        return output;
    }
}