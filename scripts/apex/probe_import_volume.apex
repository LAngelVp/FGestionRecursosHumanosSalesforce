class VolumeProbe {
    String prefix='PERF-VOL-'+String.valueOf(Crypto.getRandomLong()).replace('-','').left(12);
    Integer count=200,batchSize=(Integer)HR_PolicyService.settings('BulkLimits').get('batch'),batches=0,pages=0,fieldCount=0,privateCount=0;
    String site=prefix+'-B',unit=prefix+'-D',ancestor=prefix+'-ROOT',job=prefix+'-P',boss=prefix+'-LEAD';Id shiftId;
    Map<String,List<Map<String,Object>>> fields=new Map<String,List<Map<String,Object>>>();Map<String,Map<String,String>> layouts=new Map<String,Map<String,String>>();
    void require(Boolean ok){if(!ok){throw HR_Exception.invalidConfig();}}
    void discover(String kind){Map<String,Object> schema=HR_BulkImportService.getEntitySchema(kind);List<Map<String,Object>> discovered=(List<Map<String,Object>>)schema.get('fields');fields.put(kind,discovered);Map<String,String> layout=new Map<String,String>();for(Integer index=0;index<discovered.size();index++){Map<String,Object> field=discovered[index];layout.put('col'+index,(String)field.get('apiName'));if((Boolean)field.get('sensitive')){privateCount++;}}layouts.put(kind,layout);fieldCount+=discovered.size();}
    void dependencies(){
        HR_Branch__c branch=new HR_Branch__c(Name=site,HR_Code__c=site,HR_Country__c='CA');HR_Operations.save(branch,System.Label.HR_CORE_ERR_DATA);
        HR_Department__c root=new HR_Department__c(Name=ancestor,HR_Code__c=ancestor,HR_Branch__c=branch.Id),department=new HR_Department__c(Name=unit,HR_Code__c=unit,HR_Branch__c=branch.Id);HR_Operations.saveAll(new List<SObject>{root,department},System.Label.HR_CORE_ERR_DATA);
        HR_Position__c position=new HR_Position__c(Name=job,HR_Code__c=job,HR_Department__c=department.Id);HR_Operations.save(position,System.Label.HR_CORE_ERR_DATA);
        HR_Shift__c shift=new HR_Shift__c(Name=prefix+'-SHIFT',HR_Start_Time__c=Time.newInstance(8,0,0,0),HR_End_Time__c=Time.newInstance(17,0,0,0),HR_Tolerance_Minutes__c=5,HR_Work_Days__c='1;2;3;4;5');HR_Operations.save(shift,System.Label.HR_CORE_ERR_DATA);shiftId=shift.Id;
        HR_Operations.save(new HR_Employee__c(HR_Employee_Code__c=boss,HR_First_Name__c='Li',HR_Last_Name__c='Responsable',HR_Tax_ID__c=boss,HR_Email__c=boss+'@example.invalid',HR_Hire_Date__c=Date.today().addYears(-1),HR_Branch__c=branch.Id,HR_Department__c=department.Id,HR_Position__c=position.Id),System.Label.HR_CORE_ERR_DATA);
    }
    String sample(String kind,Map<String,Object> field,String code,Integer index){String name=(String)field.get('semantic'),type=(String)field.get('dataType');
        if((Boolean)field.get('externalKey')||name=='Name'){return code;}if(type=='REFERENCE'){if(field.get('referenceMode')=='id'){require(name=='Shift');return String.valueOf(shiftId);}String related=(String)field.get('referenceEntity');return related=='branch'?site:related=='position'?job:related=='employee'?boss:name=='Parent_Department'?ancestor:unit;}
        if(type=='PICKLIST'||type=='MULTIPICKLIST'){List<Map<String,String>> choices=(List<Map<String,String>>)field.get('picklistValues');require(!choices.isEmpty());if(name=='Status'){return HR_ConfigService.getText('EmployeeOff');}return choices[0].get('label');}
        if(new Set<String>{'First_Name','Last_Name','Legal_Name'}.contains(name)){return 'Li Prueba';}if(name=='Country'){return 'CA';}if(name=='Timezone'){return 'America/Toronto';}
        if(name=='Bank_Account'){return String.valueOf(index+1).leftPad(18,'0');}if(name=='SSN'){return String.valueOf(index+1).leftPad(11,'0');}if(name=='Tax_ID'){return code;}
        if(type=='EMAIL'){return code+(name=='Personal_Email'?'.private':'')+'@example.invalid';}if(type=='PHONE'){return '5555550101';}if(type=='URL'){return 'https://example.invalid';}
        if(type=='BOOLEAN'){return 'sí';}if(type=='DATE'){return String.valueOf(name=='Birth_Date'?Date.today().addYears(-30):name=='Hire_Date'?Date.today().addYears(-1):Date.today());}if(type=='DATETIME'){return '2025-01-02T09:00:00Z';}
        if(new Set<String>{'DOUBLE','INTEGER','PERCENT','CURRENCY'}.contains(type)){return name=='Min_Salary'?'10':name=='Max_Salary'?'20':name=='Current_Salary'?'19.53':'1';}
        return (prefix+' muestra').left(Math.min((Integer)field.get('maxLength'),prefix.length()+8));
    }
    Map<String,String> values(String kind,String code,Integer index){Map<String,String> row=new Map<String,String>();List<Map<String,Object>> available=fields.get(kind);for(Integer position=0;position<available.size();position++){String value=sample(kind,available[position],code,index);require(String.isNotBlank(value));row.put('col'+position,value);}return row;}
    void apply(String kind,Id run,Integer offset,List<Map<String,String>> rows){String payload=JSON.serialize(rows);Integer before=Limits.getDmlStatements();
        System.debug(LoggingLevel.INFO,'HR_DYNAMIC_STAGE='+kind+':preview');
        List<Map<String,Object>> preview=HR_BulkImportService.prevalidateBatch(kind,layouts.get(kind),payload,null);require(preview.size()==rows.size()&&Limits.getDmlStatements()==before);for(Map<String,Object> item:preview){require((Boolean)item.get('ok'));}
        System.debug(LoggingLevel.INFO,'HR_DYNAMIC_STAGE='+kind+':commit');List<Map<String,Object>> result=HR_BulkImportService.commitBatch(run,offset,layouts.get(kind),payload);require(result.size()==rows.size());for(Map<String,Object> row:result){require((Boolean)row.get('ok')&&row.keySet()==new Set<String>{'line','ok','error'});}}
    void measure(){
        Savepoint checkpoint=Database.setSavepoint();String evidence;
        try{
            System.debug(LoggingLevel.INFO,'HR_DYNAMIC_STAGE=setup');dependencies();for(String kind:new List<String>{'branch','department','position','employee'}){System.debug(LoggingLevel.INFO,'HR_DYNAMIC_STAGE='+kind+':generate');discover(kind);if(kind!='employee'){apply(kind,HR_BulkImportService.startImport(kind,1),0,new List<Map<String,String>>{values(kind,kind=='branch'?site:kind=='department'?unit:job,0)});}}require(privateCount>=3);
            Integer queries=Limits.getQueries(),statements=Limits.getDmlStatements(),written=Limits.getDmlRows(),cpu=Limits.getCpuTime();Id run=HR_BulkImportService.startImport('employee',count);
            for(Integer offset=0;offset<count;offset+=batchSize){List<Map<String,String>> rows=new List<Map<String,String>>();for(Integer index=offset;index<Math.min(offset+batchSize,count);index++){
                rows.add(values('employee',prefix+'-E'+String.valueOf(index),index));}apply('employee',run,offset,rows);batches++;}
            System.debug(LoggingLevel.INFO,'HR_DYNAMIC_STAGE=pages');Id cursor;Set<Id> seen=new Set<Id>();do{Map<String,Object> page=HR_DirectoryController.page(prefix+'-E',null,null,null,false,null,cursor);for(Map<String,Object> row:(List<Map<String,Object>>)page.get('rows')){require(String.valueOf(row.get('code')).startsWith(prefix+'-E')&&seen.add((Id)row.get('Id')));}cursor=(Id)page.get('afterId');pages++;}while(cursor!=null);
            require(seen.size()==count);evidence=String.join(new List<String>{String.valueOf(count),String.valueOf(batches),String.valueOf(pages),String.valueOf(Limits.getQueries()-queries),String.valueOf(Limits.getDmlStatements()-statements),String.valueOf(Limits.getDmlRows()-written),String.valueOf(Limits.getCpuTime()-cpu),String.valueOf(fieldCount),String.valueOf(privateCount)},',');
        }finally{Database.rollback(checkpoint);Database.releaseSavepoint(checkpoint);}
        System.debug(LoggingLevel.INFO,'HR_DYNAMIC_VOLUME='+evidence);
    }
}
new VolumeProbe().measure();