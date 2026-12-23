@isTest private with sharing class HR_PolicyAckSharingService_Test {
    private static Integer direct(Id receipt){return HR_TestDataFactory.byIds(HR_Employee_Policy_Ack__c.SObjectType,new Set<Id>{receipt},new List<Schema.SObjectField>()).size();}
    @isTest static void beneficiaryReassignmentRevokesTheOriginalSigner(){
        User original=HR_TestDataFactory.minimumUser(),replacement=HR_TestDataFactory.minimumUser();
        for(User login:new List<User>{original,replacement}){HR_TestDataFactory.grantPersona(login,'HR_Empleado_PS');}
        Id employee,policy,receipt;System.runAs(new User(Id=UserInfo.getUserId())){
            employee=HR_TestDataFactory.coreStaff(1,original.Id)[0].Id;HR_TestDataFactory.shareEmployee(employee,replacement.Id);policy=HR_TestDataFactory.corePolicy();
            HR_TestDataFactory.persist(new List<SObject>{new HR_Company_Policy__Share(ParentId=policy,UserOrGroupId=original.Id,AccessLevel='Read',RowCause=Schema.HR_Company_Policy__Share.RowCause.Manual)});
        }
        Test.startTest();System.runAs(original){receipt=HR_CompanyPolicyService.accept(policy,null,null);Assert.areEqual(1,direct(receipt));}
        System.runAs(replacement){Assert.areEqual(0,direct(receipt));}
        System.runAs(new User(Id=UserInfo.getUserId())){Assert.isFalse(Database.update(new HR_Employee__c(Id=employee,HR_User__c=replacement.Id),false,AccessLevel.USER_MODE).isSuccess());HR_EmployeeHandler.transitionIdentity(employee,original.Id,replacement.Id);}
        System.runAs(original){Assert.areEqual(0,direct(receipt));}System.runAs(replacement){Assert.areEqual(1,direct(receipt));}Test.stopTest();
        try{new HR_PolicyAckSharingService().handle(null,null,null);Assert.fail();}catch(HR_Exception denied){Assert.areEqual(System.Label.HR_CORE_ERR_ACCESS,denied.getMessage());}
    }
    @isTest static void operatorCanMigrateOwnBindingButAnEmployeeCannotMigrateAnother(){
        User replacement=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(replacement,'HR_Empleado_PS');Id employee,receipt;
        System.runAs(new User(Id=UserInfo.getUserId())){employee=HR_TestDataFactory.coreStaff(1,UserInfo.getUserId())[0].Id;HR_TestDataFactory.shareEmployee(employee,replacement.Id);
            receipt=HR_CompanyPolicyService.accept(HR_TestDataFactory.corePolicy(),null,null);}
        Test.startTest();System.runAs(replacement){try{HR_EmployeeHandler.reassignIdentity(employee,UserInfo.getUserId(),replacement.Id);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_ORG_ERR_POLICY,denied.getMessage());}Assert.areEqual(0,direct(receipt));}
        System.runAs(new User(Id=UserInfo.getUserId())){HR_EmployeeHandler.reassignIdentity(employee,UserInfo.getUserId(),replacement.Id);}
        System.runAs(replacement){Assert.areEqual(1,direct(receipt));}Test.stopTest();
    }
}