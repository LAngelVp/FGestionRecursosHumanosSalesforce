class VolumeProbe {
    String prefix='PERF-VOL-'+String.valueOf(Crypto.getRandomLong()).replace('-','').left(12);
    Integer count=200,batchSize=(Integer)HR_PolicyService.settings('BulkLimits').get('batch'),batches=0,pages=0;
    String site=prefix+'-B',unit=prefix+'-D',job=prefix+'-P';
    void require(Boolean ok){if(!ok){throw HR_Exception.invalidConfig();}}
    void apply(Id run,Integer offset,List<Map<String,String>> rows){List<Map<String,Object>> result=HR_BulkImportService.applyBatch(run,offset,JSON.serialize(rows));require(result.size()==rows.size());for(Map<String,Object> row:result){require((Boolean)row.get('ok'));}}
    void catalogue(String kind,Map<String,String> values){apply(HR_BulkImportService.startImport(kind,1),0,new List<Map<String,String>>{values});}
    void measure(){
        Savepoint checkpoint=Database.setSavepoint();String evidence;
        try{
            catalogue('branches',new Map<String,String>{'code'=>site,'name'=>site,'country'=>'CA'});
            catalogue('departments',new Map<String,String>{'code'=>unit,'name'=>unit,'branch'=>site});
            catalogue('positions',new Map<String,String>{'code'=>job,'name'=>job,'department'=>unit});
            Integer queries=Limits.getQueries(),statements=Limits.getDmlStatements(),written=Limits.getDmlRows(),cpu=Limits.getCpuTime();Id run=HR_BulkImportService.startImport('employees',count);
            for(Integer offset=0;offset<count;offset+=batchSize){List<Map<String,String>> rows=new List<Map<String,String>>();for(Integer index=offset;index<Math.min(offset+batchSize,count);index++){
                String code=prefix+'-'+String.valueOf(index);rows.add(new Map<String,String>{'code'=>code,'first'=>'Li','last'=>'Prueba','email'=>code+'@example.invalid','tax'=>code,'hired'=>String.valueOf(Date.today()),'branch'=>site,'department'=>unit,'position'=>job,'manager'=>''});}
                apply(run,offset,rows);batches++;}
            Id cursor;Set<Id> seen=new Set<Id>();do{Map<String,Object> page=HR_DirectoryController.page(prefix,null,null,null,false,null,cursor);for(Map<String,Object> row:(List<Map<String,Object>>)page.get('rows')){require(String.valueOf(row.get('code')).startsWith(prefix)&&seen.add((Id)row.get('Id')));}cursor=(Id)page.get('afterId');pages++;}while(cursor!=null);
            require(seen.size()==count);evidence=String.join(new List<String>{String.valueOf(count),String.valueOf(batches),String.valueOf(pages),String.valueOf(Limits.getQueries()-queries),String.valueOf(Limits.getDmlStatements()-statements),String.valueOf(Limits.getDmlRows()-written),String.valueOf(Limits.getCpuTime()-cpu)},',');
        }finally{Database.rollback(checkpoint);Database.releaseSavepoint(checkpoint);}
        System.debug(LoggingLevel.INFO,'HR11_VOLUME='+evidence);
    }
}
new VolumeProbe().measure();