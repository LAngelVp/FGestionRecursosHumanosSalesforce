@isTest private with sharing class HR_ServiceRequestService_Test {
    private static Id submit(Id employee,String type,String proposal){return HR_ServiceRequestService.submit(employee,HR_ServiceRequestService.state(type),'Caso sintético',proposal);}
    @isTest static void decisionsApplyOnlyApprovedFieldsAndAudit(){
        Id employee=HR_TestDataFactory.coreStaff(1,UserInfo.getUserId())[0].Id;Id address=submit(employee,'address','Domicilio de prueba');Id phone=submit(employee,'contact','+52 55 5555 0101');Id email=submit(employee,'contact','approved@example.invalid');Id rejected=submit(employee,'address','No aplicar');
        Test.startTest();HR_ServiceRequestService.resolve(address,'review',null);HR_ServiceRequestService.resolve(address,'yes','Validada');HR_ServiceRequestService.resolve(phone,'yes',null);HR_ServiceRequestService.resolve(email,'yes',null);HR_ServiceRequestService.resolve(rejected,'no','Rechazada');Test.stopTest();
        HR_Employee__c person=(HR_Employee__c)HR_TestDataFactory.byIds(HR_Employee__c.SObjectType,new Set<Id>{employee},new List<Schema.SObjectField>{HR_Employee__c.HR_Address__c,HR_Employee__c.HR_Phone__c,HR_Employee__c.HR_Email__c})[0];Assert.areEqual('Domicilio de prueba',person.HR_Address__c);Assert.areEqual('+52 55 5555 0101',person.HR_Phone__c);Assert.areEqual('approved@example.invalid',person.HR_Email__c);
        HR_Service_Request__c result=HR_ServiceRequestService.byId(address,false);Assert.areEqual(UserInfo.getUserId(),result.HR_Requested_By__c);Assert.areEqual(UserInfo.getUserId(),result.HR_Resolved_By__c);Assert.isNotNull(result.HR_Resolved_Date__c);Assert.areEqual(HR_ServiceRequestService.workflow().get('approved'),result.HR_Status__c);Assert.areEqual(HR_ServiceRequestService.state('no'),HR_ServiceRequestService.byId(rejected,false).HR_Status__c);
        List<SObject> evidence=HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(address)},'action'=>HR_ConfigService.getText('AuditApprove')});Assert.areEqual(1,evidence.size());Assert.areEqual(4,HR_ServiceRequestService.requests().size());
        try{HR_ServiceRequestService.resolve(address,'no',null);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,denied.getMessage());}
        Assert.isFalse(Database.update(new HR_Service_Request__c(Id=address,HR_Status__c=HR_ServiceRequestService.state('open')),false,AccessLevel.USER_MODE).isSuccess());
    }
    @isTest static void invalidProposalDoesNotResolveOrChangeEmployee(){Id employee=HR_TestDataFactory.coreStaff(1,null)[0].Id;Id requestId=submit(employee,'contact','not a phone');
        try{HR_ServiceRequestService.resolve(requestId,'yes',null);Assert.fail();}catch(AuraHandledException invalid){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,invalid.getMessage());}
        Assert.areEqual(HR_ServiceRequestService.state('open'),HR_ServiceRequestService.byId(requestId,false).HR_Status__c);
        try{HR_ServiceRequestService.submit(employee,null,' ',null);Assert.fail();}catch(AuraHandledException invalid){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,invalid.getMessage());}}
    @isTest static void leaderCanSubmitForUnlicensedTeamButCannotDecide(){User leader=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(leader,'HR_Gerente_PS');List<HR_Employee__c> staff;
        System.runAs(new User(Id=UserInfo.getUserId())){staff=HR_TestDataFactory.coreStaff(3,leader.Id);}
        System.runAs(leader){Assert.areEqual(2,HR_ServiceRequestService.employees().size());Id requestId=submit(staff[1].Id,'letter',null);Assert.isNotNull(requestId);Assert.areEqual(1,HR_ServiceRequestService.requests().size());
            try{submit(staff[2].Id,'letter',null);Assert.fail();}catch(AuraHandledException denied){Assert.isNotNull(denied.getMessage());}
            try{HR_ServiceRequestService.resolve(requestId,'yes',null);Assert.fail();}catch(AuraHandledException denied){Assert.isNotNull(denied.getMessage());}}
    }
}