@isTest private with sharing class HR_ContractApprovalService_Test {
    private static void route(Boolean reject){
        User lead=HR_TestDataFactory.minimumUser(),director=HR_TestDataFactory.minimumUser(),alternate=HR_TestDataFactory.minimumUser();for(User actor:new List<User>{lead,director,alternate}){HR_TestDataFactory.grantPersona(actor,'HR_Gerente_PS');}
        HR_Contract__c contract;HR_Employee__c staff;List<SObject> steps;Id actor=UserInfo.getUserId();System.runAs(new User(Id=actor)){
            HR_Policy_Config__c policy=HR_PolicyService.defaults(null);policy.HR_HR_Stage__c=true;policy.HR_HR_User__c=lead.Id;policy.HR_Director_Stage__c=true;policy.HR_Director_User__c=director.Id;policy.HR_Notify_Email__c=true;HR_PolicyService.savePolicy(null,policy);
            staff=HR_TestDataFactory.activeEmployee(null,null,actor);for(User approver:new List<User>{lead,director,alternate}){HR_TestDataFactory.shareEmployee(staff.Id,approver.Id);}contract=HR_TestDataFactory.contract(staff.Id);HR_TestDataFactory.persist(new List<SObject>{contract});
            try{HR_ContractHandler.transition(contract.Id,HR_ConfigService.getText('ContractActive'));Assert.fail();}catch(AuraHandledException problem){Assert.areEqual(System.Label.HR_APR_ERR_CONTRACT,problem.getMessage());}
            Assert.areEqual(2,HR_ContractApprovalService.preview(contract.Id).size());HR_ContractApprovalService.submit(contract.Id,700,'Propuesta',reject?'[{"email":"external@example.invalid"}]':'[]');steps=HR_ContractApprovalService.queue(contract.Id);Assert.isTrue(((HR_Contract_Approval__c)steps[0]).HR_Notice_Sent__c);Assert.isTrue(((HR_Contract_Approval__c)steps[0]).HR_Email_Sent__c);
            if(reject){HR_ContractApprovalService.reassign(contract.Id,steps[0].Id,alternate.Id,'Suplencia documentada');}
        }
        Test.startTest();System.runAs(director){try{HR_ContractApprovalService.decide(contract.Id,steps[1].Id,true,null);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_APR_ERR_CONTRACT,failure.getMessage());}}
        System.runAs(reject?alternate:lead){HR_ContractApprovalService.decide(contract.Id,steps[0].Id,!reject,'Dictamen');}
        if(!reject){List<SObject> intermediate=HR_TestDataFactory.byIds(HR_Contract__c.SObjectType,new Set<Id>{contract.Id},new List<Schema.SObjectField>{HR_Contract__c.HR_Approval_Status__c});Assert.areEqual(HR_PolicyService.stage('open'),intermediate[0].get('HR_Approval_Status__c'));System.runAs(director){HR_ContractApprovalService.decide(contract.Id,steps[1].Id,true,'Confirmado');}}Test.stopTest();
        List<SObject> headers=HR_TestDataFactory.byIds(HR_Contract__c.SObjectType,new Set<Id>{contract.Id},new List<Schema.SObjectField>{HR_Contract__c.HR_Approval_Status__c,HR_Contract__c.HR_Base_Salary__c});Assert.areEqual(HR_PolicyService.stage(reject?'no':'yes'),headers[0].get('HR_Approval_Status__c'));List<SObject> people=HR_TestDataFactory.byIds(HR_Employee__c.SObjectType,new Set<Id>{staff.Id},new List<Schema.SObjectField>{HR_Employee__c.HR_Current_Salary__c});Assert.areEqual(reject?staff.HR_Current_Salary__c:700,people[0].get('HR_Current_Salary__c'));if(!reject){Assert.areEqual(700,headers[0].get('HR_Base_Salary__c'));}
    }
    @isTest static void sequenceAndFinalSalary(){route(false);}
    @isTest static void auditedSubstituteCanReject(){route(true);}
}