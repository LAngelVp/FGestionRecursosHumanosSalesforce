@isTest private with sharing class HR_BulkImportService_Test {
    private static List<Map<String,Object>> send(String kind,List<Map<String,String>> rows){return HR_BulkImportService.applyBatch(HR_BulkImportService.startImport(kind,rows.size()),0,JSON.serialize(rows));}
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