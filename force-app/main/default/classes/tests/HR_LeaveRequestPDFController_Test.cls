@isTest private with sharing class HR_LeaveRequestPDFController_Test {
    @isTest static void delegatedIndirectRequestSealsBeneficiaryAndDeniesUpwardSelection(){
        User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Gerente_PS');List<HR_Employee__c> staff=HR_TestDataFactory.employees(5);
        System.runAs(new User(Id=UserInfo.getUserId())){
            for(HR_Employee__c row:staff){row.OwnerId=actor.Id;}staff[1].HR_User__c=actor.Id;HR_TestDataFactory.persist(staff);
            HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=staff[1].Id,HR_Manager__c=staff[0].Id),new HR_Employee__c(Id=staff[2].Id,HR_Manager__c=staff[1].Id),new HR_Employee__c(Id=staff[3].Id,HR_Manager__c=staff[2].Id)},false);HR_PinService.resetPin(staff[3].Id,'718205');HR_PinService.resetPin(staff[1].Id,'504739');}
        System.runAs(actor){Map<Id,SObject> allowed=new Map<Id,SObject>(HR_VacationService.beneficiaries());Assert.areEqual(new Set<Id>{staff[1].Id,staff[2].Id,staff[3].Id},allowed.keySet());
            for(Id denied:new Set<Id>{staff[0].Id,staff[4].Id}){try{HR_VacationService.requestVerified(denied,'718205',Date.today(),Date.today(),'Permiso_Con_Goce',null);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_VAC_ERR_TEAM,failure.getMessage());}}
            Assert.isNull(HR_VacationService.requestVerified(staff[3].Id,'000000',Date.today(),Date.today(),'Permiso_Con_Goce',null));
            Id requestId=HR_VacationService.requestVerified(staff[3].Id,'718205',Date.today(),Date.today(),'Permiso_Con_Goce',null);Assert.isNotNull(requestId);Assert.areEqual(1,HR_VacationService.mine().size());
            Test.setCurrentPage(Page.HR_LeaveRequestPDF);ApexPages.currentPage().getParameters().put('id',String.valueOf(requestId));
            try{new HR_LeaveRequestPDFController();Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_APR_ERR_DECISION,failure.getMessage());}
            Assert.areEqual(HR_ConfigService.getText('ApprovedStage'),HR_LeaveRequestPDFController.printSettings().get('approved'));
            Id selfRequest=HR_VacationService.requestVerified(null,'504739',Date.today(),Date.today(),'Permiso_Con_Goce',null);Assert.isNotNull(selfRequest);
            try{HR_VacationService.decide(selfRequest,true);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_APR_ERR_DECISION,failure.getMessage());}
        }
    }
}