@isTest private with sharing class HR_NamespaceUtil_Test {
    @isTest static void namesAreQualifiedOnceAndForeignOrStandardNamesSurvive(){
        String prefix=HR_NamespaceUtil.fromClass('pilot.HR_NamespaceUtil');Assert.areEqual('pilot',prefix);Assert.isNull(HR_NamespaceUtil.fromClass('HR_NamespaceUtil'));
        for(String name:new List<String>{'HR_Employee__c','HR_Manager__r','Object_API_Name__c','HR_Query_Config__mdt','HR_Employee_Policy_Ack__Share','HR_Geo_Location__Latitude__s'}){
            Assert.areEqual(name,HR_NamespaceUtil.qualify(null,name));Assert.areEqual(prefix+'__'+name,HR_NamespaceUtil.qualify(prefix,name));Assert.areEqual(prefix+'__'+name,HR_NamespaceUtil.qualify(prefix,prefix+'__'+name));}
        Assert.areEqual('Id',HR_NamespaceUtil.qualify(prefix,'Id'));Assert.areEqual('other__Ref__c',HR_NamespaceUtil.qualify(prefix,'other__Ref__c'));
        Assert.areEqual('HR_Employee__c.AFTER_UPDATE',HR_NamespaceUtil.normalizeEvent(prefix,'pilot__HR_Employee__c.AFTER_UPDATE'));Assert.areEqual('PAYROLL.CALC',HR_NamespaceUtil.normalizeEvent(prefix,'PAYROLL.CALC'));
        Assert.isNotNull(HR_NamespaceUtil.implementation('HR_ConfigService'));Assert.isNull(HR_NamespaceUtil.lookup('unknownns','HR_ConfigService'));Assert.isNull(HR_NamespaceUtil.lookup(prefix,'foreign.HR_ConfigService'));
        try{HR_NamespaceUtil.qualify(prefix,'Id FROM User');Assert.fail();}catch(HR_Exception denied){Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_QUERY,denied.getMessage());}
    }
    @isTest static void validatesRelationshipPathsAndLeafAccessInUserMode(){
        HR_Department__c department=HR_TestDataFactory.department('Consulta de relación');HR_TestDataFactory.persist(new List<SObject>{department});
        HR_Position__c position=HR_TestDataFactory.position(department.Id);HR_TestDataFactory.persist(new List<SObject>{position});
        HR_Query_Config__mdt plan=new HR_Query_Config__mdt(Object_API_Name__c='HR_Position__c',Fields_CSV__c='Id,HR_Department__r.Name',Where_Clause__c='HR_Department__r.Name = :unit',Order_By__c='HR_Department__r.Name ASC',Query_Limit__c=2,Is_Active__c=true);
        List<SObject> rows=HR_DynamicSelector.executePlan(plan,new Map<String,Object>{'unit'=>department.Name});Assert.areEqual(1,rows.size());Assert.areEqual(department.Name,rows[0].getSObject(HR_NamespaceUtil.apiName('HR_Department__r')).get('Name'));
        Integer before=Limits.getQueries();for(String bad:new List<String>{'HR_Department__r..Name','HR_Missing__r.Name','HR_Department__r.NoSuchField','(SELECT Id FROM Users)','Name.'}){plan.Fields_CSV__c=bad;try{HR_DynamicSelector.executePlan(plan,null);Assert.fail();}catch(HR_Exception denied){Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_QUERY,denied.getMessage());}}Assert.areEqual(before,Limits.getQueries());
    }
    @isTest static void relationshipTraversalCannotRestoreSalaryFls(){
        User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Empleado_PS');
        HR_Query_Config__mdt plan=new HR_Query_Config__mdt(Object_API_Name__c='HR_Employee__c',Fields_CSV__c='Id,HR_Manager__r.HR_Current_Salary__c',Query_Limit__c=1,Is_Active__c=true);
        System.runAs(actor){Assert.isTrue(HR_Employee__c.HR_Manager__c.getDescribe().isAccessible());Assert.isFalse(HR_Employee__c.HR_Current_Salary__c.getDescribe().isAccessible());Integer before=Limits.getQueries();
            try{HR_DynamicSelector.executePlan(plan,null);Assert.fail();}catch(HR_Exception denied){Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_QUERY,denied.getMessage());}Assert.areEqual(before,Limits.getQueries());}
    }
}