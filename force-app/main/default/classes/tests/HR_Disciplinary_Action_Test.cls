@isTest private with sharing class HR_Disciplinary_Action_Test {
    @isTest static void legalCreatesEvidenceWhileCommercialPersonasCannotRead(){
        User legal=HR_TestDataFactory.minimumUser(),leader=HR_TestDataFactory.minimumUser(),worker=HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(legal,'HR_Legal_Confidential_PS');HR_TestDataFactory.grantPersona(leader,'HR_Gerente_PS');HR_TestDataFactory.grantPersona(worker,'HR_Empleado_PS');Id employee,actId;
        System.runAs(new User(Id=UserInfo.getUserId())){HR_Employee__c staff=HR_TestDataFactory.coreStaff(1,legal.Id)[0];employee=staff.Id;HR_TestDataFactory.shareEmployee(employee,leader.Id);HR_TestDataFactory.shareEmployee(employee,worker.Id);}
        System.runAs(legal){Assert.isTrue(HR_Disciplinary_Action__c.SObjectType.getDescribe().isCreateable());Assert.isFalse(HR_Disciplinary_Action__c.SObjectType.getDescribe().isDeletable());
            HR_Disciplinary_Action__c act=new HR_Disciplinary_Action__c(HR_Employee__c=employee,HR_Incident_Date__c=Date.today(),HR_Description__c='Evidencia sintética');HR_TestDataFactory.persist(new List<SObject>{act});actId=act.Id;
            Assert.areEqual(actId,HR_ServiceRequestService.acts(employee)[0].Id);HR_TestDataFactory.persist(new List<SObject>{new ContentVersion(Title='Prueba',PathOnClient='prueba.pdf',VersionData=HR_TestDataFactory.corePdf(),FirstPublishLocationId=actId)});
            Assert.areEqual(1,HR_DynamicSelector.executeQuery('CorePolicyLinks',new Map<String,Object>{'entry'=>actId}).size());}
        for(User actor:new List<User>{leader,worker}){System.runAs(actor){Assert.isFalse(HR_Disciplinary_Action__c.SObjectType.getDescribe().isAccessible());Assert.isFalse(HR_Disciplinary_Action__c.SObjectType.getDescribe().isDeletable());
            try{HR_ServiceRequestService.acts(employee);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_ACCESS,denied.getMessage());}
            Assert.isTrue(HR_DynamicSelector.executeQuery('CorePolicyLinks',new Map<String,Object>{'entry'=>actId}).isEmpty());}}
    }
    @isTest static void validatesDescriptionInBulk(){Id employee=HR_TestDataFactory.coreStaff(1,null)[0].Id;List<HR_Disciplinary_Action__c> rows=new List<HR_Disciplinary_Action__c>();
        for(Integer index=0;index<HR_TestDataFactory.BULK_SIZE;index++){rows.add(new HR_Disciplinary_Action__c(HR_Employee__c=employee,HR_Incident_Date__c=Date.today(),HR_Description__c='Caso '+index));}
        Test.startTest();HR_TestDataFactory.persist(rows);Assert.areEqual(rows.size(),HR_ServiceRequestService.acts(employee).size());
        Assert.isFalse(Database.insert(new HR_Disciplinary_Action__c(HR_Employee__c=employee,HR_Incident_Date__c=Date.today()),false,AccessLevel.USER_MODE).isSuccess());
        Assert.isFalse(Database.delete(rows[0],false,AccessLevel.USER_MODE).isSuccess());Test.stopTest();}
}