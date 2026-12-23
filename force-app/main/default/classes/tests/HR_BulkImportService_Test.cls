@isTest private with sharing class HR_BulkImportService_Test {
    @isTest static void discoversBusinessFieldsButNeverTechnicalIdentity(){
        Integer before=Limits.getQueries();for(String kind:new List<String>{'branch','department','position','employee'}){
            Map<String,Object> schema=HR_BulkImportService.getEntitySchema(kind);List<Map<String,Object>> fields=(List<Map<String,Object>>)schema.get('fields');Assert.isTrue(fields.size()>3);Assert.areEqual(true,fields[0].get('externalKey'));
            Set<String> names=new Set<String>();for(Map<String,Object> field:fields){names.add((String)field.get('apiName'));Assert.isNotNull(field.get('label'));}
            Assert.isFalse(names.contains('OwnerId'));Assert.isFalse(names.contains('HR_User__c'));Assert.isFalse(names.contains('HR_Pin_Hash__c'));if(kind=='employee'){Assert.isTrue(names.contains('HR_Current_Salary__c'));Assert.isFalse(names.contains('Name'));Assert.isFalse(names.contains('HR_Tenure_Days__c'));}
        }Assert.areEqual(before,Limits.getQueries());
    }
    @isTest static void mapsAliasesAndCoercesDescribeTypesWithoutEchoingInput(){
        HR_BulkImportSchema.Entity unit=HR_BulkImportSchema.get('department');Map<String,String> mapping=unit.suggest(new List<String>{'CÓDIGO','nombre','SUCURSAL','IGNORAR'});
        Assert.areEqual('HR_Code__c',mapping.get('CÓDIGO'));Assert.isNull(mapping.get('IGNORAR'));Assert.areEqual(3,unit.mapColumns(mapping).size());
        HR_BulkImportSchema.Field flag=unit.fields.get('HR_Is_Active__c');Assert.areEqual(true,HR_BulkImportSchema.scalar(flag,'Sí','MX'));Assert.areEqual(false,HR_BulkImportSchema.scalar(flag,'NO','MX'));
        HR_BulkImportSchema.Field pick=unit.fields.get('HR_Department_Type__c');Map<String,String> choice=pick.picklistValues[0];Assert.areEqual(choice.get('value'),HR_BulkImportSchema.scalar(pick,choice.get('label').toUpperCase(),'MX'));
        for(String bad:new List<String>{'100000000000000000000000','1.999999','USD 15'}){try{HR_BulkImportSchema.scalar(unit.fields.get('HR_Annual_Budget__c'),bad,'MX');Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_UX_ERR_FORMAT,denied.getMessage());}}
        HR_BulkImportSchema.Field dateField=HR_BulkImportSchema.get('employee').fields.get('HR_Hire_Date__c');Assert.areEqual(Date.newInstance(2024,2,29),HR_BulkImportSchema.scalar(dateField,'2024-02-29','MX'));
        mapping.put('forged','OwnerId');try{unit.mapColumns(mapping);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_ACCESS,denied.getMessage());}
    }
    private static List<Map<String,Object>> send(String kind,List<Map<String,String>> rows){return HR_BulkImportService.applyBatch(HR_BulkImportService.startImport(kind,rows.size()),0,JSON.serialize(rows));}
    private static Id mapped(String entity,Map<String,String> layout,Map<String,String> row){
        String payload=JSON.serialize(new List<Map<String,String>>{row});Integer before=Limits.getDmlStatements();
        Assert.areEqual(true,HR_BulkImportService.prevalidateBatch(entity,layout,payload,null)[0].get('ok'));Assert.areEqual(before,Limits.getDmlStatements());
        Id run=HR_BulkImportService.startImport(entity,1);Assert.areEqual(true,HR_BulkImportService.commitBatch(run,0,layout,payload)[0].get('ok'));return run;
    }
    @isTest static void customColumnsPreserveBlankAndUnmappedOptionals(){
        Map<String,String> layout=new Map<String,String>{'Clave NOI'=>'HR_Code__c','Centro'=>'Name','Pais'=>'HR_Country__c','Ciudad de trabajo'=>'HR_City__c','Direccion de envio'=>'HR_Address__c','Activo'=>'HR_Is_Active__c'};
        Map<String,String> values=new Map<String,String>{'Clave NOI'=>'PERF-VOL-FLEX','Centro'=>'Centro Norte','Pais'=>'MX','Ciudad de trabajo'=>'Monterrey','Direccion de envio'=>'Unidad central','Activo'=>'sí'};
        Test.startTest();mapped('branch',layout,values);layout.remove('Direccion de envio');values.remove('Direccion de envio');values.put('Ciudad de trabajo','  ');values.put('Activo','no');values.put('Centro','Centro Sur');mapped('branch',layout,values);
        List<SObject> ids=HR_DynamicSelector.executeQuery('BulkBranches',new Map<String,Object>{'keys'=>new Set<String>{'PERF-VOL-FLEX'}});Assert.areEqual(1,ids.size());
        HR_Branch__c actual=(HR_Branch__c)HR_TestDataFactory.byIds(HR_Branch__c.SObjectType,new Set<Id>{ids[0].Id},new List<Schema.SObjectField>{HR_Branch__c.Name,HR_Branch__c.HR_City__c,HR_Branch__c.HR_Address__c,HR_Branch__c.HR_Is_Active__c})[0];
        Assert.areEqual('Centro Sur',actual.Name);Assert.areEqual('Monterrey',actual.HR_City__c);Assert.areEqual('Unidad central',actual.HR_Address__c);Assert.isFalse(actual.HR_Is_Active__c);Test.stopTest();
    }
    @isTest static void departmentParentIsResolvedByCodeAndCyclesAreDenied(){
        HR_TestDataFactory.branch('PERF-VOL-SITE');Map<String,String> layout=new Map<String,String>{'Clave'=>'HR_Code__c','Unidad'=>'Name','Sede'=>'HR_Branch__c','Superior'=>'HR_Parent_Department__c','Tipo'=>'HR_Department_Type__c'};
        Map<String,String> data=new Map<String,String>{'Clave'=>'PERF-VOL-ROOT','Unidad'=>'Raíz','Sede'=>'PERF-VOL-SITE','Tipo'=>HR_BulkImportSchema.get('department').fields.get('HR_Department_Type__c').picklistValues[0].get('label').toUpperCase()};
        Test.startTest();mapped('department',layout,data);data.put('Clave','PERF-VOL-LEAF');data.put('Superior','PERF-VOL-ROOT');mapped('department',layout,data);
        data.put('Clave','PERF-VOL-ROOT');data.put('Superior','PERF-VOL-LEAF');String payload=JSON.serialize(new List<Map<String,String>>{data});
        Assert.areEqual(System.Label.HR_ORG_ERR_IMPORT_PARENT,HR_BulkImportService.prevalidateBatch('department',layout,payload,null)[0].get('error'));
        Assert.areEqual(false,HR_BulkImportService.commitBatch(HR_BulkImportService.startImport('department',1),0,layout,payload)[0].get('ok'));Test.stopTest();
    }
    @isTest static void mappedEmployeeRedactsAllPrivateValuesFromResponsesAndAudit(){
        HR_Branch__c site=HR_TestDataFactory.branch('PERF-VOL-SAFE');HR_PayrollData.write(new List<SObject>{new HR_Branch__c(Id=site.Id,HR_Country__c='MX')},false);
        HR_Department__c unit=HR_TestDataFactory.department('Unidad');unit.HR_Code__c='PERF-VOL-UNIT';unit.HR_Branch__c=site.Id;HR_TestDataFactory.persist(new List<SObject>{unit});
        HR_Position__c job=HR_TestDataFactory.position(unit.Id);job.HR_Code__c='PERF-VOL-JOB';HR_TestDataFactory.persist(new List<SObject>{job});
        Map<String,String> row=new Map<String,String>{'code'=>'PERF-VOL-SENSITIVE','first'=>'Li','last'=>'Prueba','email'=>'sensitive@example.invalid','tax'=>'ABC010101Z19','hired'=>'2025-01-02','branch'=>site.HR_Code__c,'department'=>unit.HR_Code__c,'position'=>job.HR_Code__c,'salario'=>'8743.19','cuenta sintética'=>'000123456789012345','nss'=>'00000000319'};
        Map<String,String> layout=HR_BulkImportSchema.get('employee').suggest(new List<String>(row.keySet()));layout.put('cuenta sintética','HR_Bank_Account__c');layout.put('nss','HR_SSN__c');layout.put('salario','HR_Current_Salary__c');
        Map<String,String> rejected=row.clone();rejected.put('code','PERF-VOL-BAD');rejected.put('nss','999X8887776');String payload=JSON.serialize(new List<Map<String,String>>{row,rejected});
        Test.startTest();List<Map<String,Object>> preview=HR_BulkImportService.prevalidateBatch('employee',layout,payload,null);Id run=HR_BulkImportService.startImport('employee',2);List<Map<String,Object>> result=HR_BulkImportService.commitBatch(run,0,layout,payload);
        Assert.areEqual(true,result[0].get('ok'));Assert.areEqual(false,result[1].get('ok'));Assert.areEqual(System.Label.HR_UX_ERR_FORMAT,preview[1].get('error'));Assert.areEqual(2,HR_BulkImportService.commitBatch(run,0,layout,payload).size());
        Id employee=HR_DynamicSelector.executeQuery('BulkManagers',new Map<String,Object>{'keys'=>new Set<String>{row.get('code')}})[0].Id;
        List<SObject> logs=HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(employee),String.valueOf(run)},'action'=>HR_ConfigService.getText('AuditCreate')});
        String evidence=JSON.serialize(preview)+JSON.serialize(result)+JSON.serialize(logs);for(String secret:new List<String>{row.get('salario'),row.get('cuenta sintética'),row.get('nss'),rejected.get('nss')}){Assert.isFalse(evidence.contains(secret));}
        Integer summaries=0;for(SObject item:logs){if(((HR_Audit_Log__c)item).HR_Record_Id__c==String.valueOf(run)){summaries++;}}Assert.areEqual(1,summaries);Test.stopTest();
    }
    @isTest static void enterprisePermissionDoesNotOverrideFieldSecurity(){
        User actor=HR_TestDataFactory.limitedImportAdmin();System.runAs(actor){Assert.isTrue(FeatureManagement.checkPermission('HR_Manage_Enterprise'));Assert.isTrue(HR_Employee__c.HR_Current_Salary__c.getDescribe().isAccessible());Assert.isFalse(HR_Employee__c.HR_Current_Salary__c.getDescribe().isUpdateable());
            HR_BulkImportSchema.Entity entity=HR_BulkImportSchema.get('employee');Map<String,String> mapFields=new Map<String,String>();for(HR_BulkImportSchema.Field field:entity.ordered){if(field.required){mapFields.put(field.apiName,field.apiName);}}Assert.isFalse(entity.fields.containsKey('HR_Current_Salary__c'));mapFields.put('sueldo','HR_Current_Salary__c');
            try{HR_BulkImportService.prevalidateBatch('employee',mapFields,'[{"sueldo":"9876.43"}]',null);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_ACCESS,denied.getMessage());}}
    }
    @isTest static void importsStructureInOrderAndAuditsOnce(){
        String site='PERF-VOL-S',unit='PERF-VOL-D',job='PERF-VOL-P';Assert.isNotNull(HR_BulkImportService.settings().get('schemas'));
        Assert.areEqual(true,send('branches',new List<Map<String,String>>{new Map<String,String>{'code'=>site,'name'=>'Sucursal','country'=>'CA'}})[0].get('ok'));
        Assert.areEqual(true,send('departments',new List<Map<String,String>>{new Map<String,String>{'code'=>unit,'name'=>'Departamento','branch'=>site}})[0].get('ok'));
        Assert.areEqual(true,send('positions',new List<Map<String,String>>{new Map<String,String>{'code'=>job,'name'=>'Puesto','department'=>unit}})[0].get('ok'));
        Map<String,String> sample=new Map<String,String>{'code'=>'PERF-VOL-E','first'=>'Li','last'=>'Jean-Luc','email'=>'unit@example.invalid','tax'=>'CA-0001','hired'=>'2025-01-02','branch'=>site,'department'=>unit,'position'=>job,'manager'=>''};
        Map<String,String> bad=sample.clone();bad.put('code','PERF-VOL-BAD');bad.put('department','UNKNOWN');Map<String,String> mail=sample.clone();mail.put('code','PERF-VOL-MAIL');mail.put('email','invalid');
        List<Map<String,String>> chunk=new List<Map<String,String>>{sample,bad,mail};String payload=JSON.serialize(chunk);Integer before=Limits.getDmlStatements();
        List<Map<String,Object>> preview=HR_BulkImportService.preview('employees',payload);Assert.areEqual(before,Limits.getDmlStatements());Assert.areEqual(true,preview[0].get('ok'));Assert.areEqual(false,preview[1].get('ok'));Assert.areEqual(false,preview[2].get('ok'));
        Id run=HR_BulkImportService.startImport('employees',4);Test.startTest();List<Map<String,Object>> applied=HR_BulkImportService.applyBatch(run,0,payload);Assert.areEqual(true,applied[0].get('ok'));before=Limits.getDmlStatements();Assert.areEqual(3,HR_BulkImportService.applyBatch(run,0,payload).size());Assert.areEqual(before,Limits.getDmlStatements());
        String last=JSON.serialize(new List<Map<String,String>>{sample});Assert.areEqual(System.Label.HR_CORE_ERR_DUPLICATE,HR_BulkImportService.applyBatch(run,3,last)[0].get('error'));before=Limits.getDmlStatements();HR_BulkImportService.applyBatch(run,3,last);Assert.areEqual(before,Limits.getDmlStatements());
        List<SObject> logs=HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(run)},'action'=>HR_ConfigService.getText('AuditCreate')});Assert.areEqual(1,logs.size());
        Map<String,String> child=sample.clone();child.put('code','PERF-VOL-CH');child.put('manager',sample.get('code'));Assert.areEqual(false,HR_BulkImportService.preview('employees',JSON.serialize(new List<Map<String,String>>{child}))[0].get('ok'));
        child.put('email','child@example.invalid');child.put('tax','CA-0002');Assert.areEqual(true,send('employees',new List<Map<String,String>>{child})[0].get('ok'));
        sample.put('manager',child.get('code'));Assert.areEqual(false,HR_BulkImportService.preview('employees',JSON.serialize(new List<Map<String,String>>{sample}))[0].get('ok'));Test.stopTest();
    }
    @isTest static void refusesNonAdminAndForgedInputs(){User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Gerente_PS');System.runAs(actor){try{HR_BulkImportService.startImport('employees',1);Assert.fail();}catch(AuraHandledException denied){Assert.isFalse(HR_Import_Run__c.SObjectType.getDescribe().isCreateable());}}
        for(String bad:new List<String>{'','[]','{','null'}){try{HR_BulkImportService.preview('employees',bad);Assert.fail();}catch(AuraHandledException denied){Assert.isNotNull(denied.getMessage());}}
        List<Map<String,Object>> invalid=HR_BulkImportService.preview('branches','[{"code":"AA","name":"test","country":"CA","OwnerId":"forged"},{"code":"A?"}]');Assert.areEqual(false,invalid[0].get('ok'));Assert.areEqual(false,invalid[1].get('ok'));
    }
}