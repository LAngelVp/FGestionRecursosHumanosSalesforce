@isTest
private with sharing class HR_ContractHandler_Test {
    @isTest static void bulkCreationAndSignatureAreAuditedWithoutValues() {
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);HR_TestDataFactory.persist(staff);
        List<HR_Contract__c> contracts=new List<HR_Contract__c>();for(Integer index=0;index<HR_TestDataFactory.BULK_SIZE;index++){contracts.add(HR_TestDataFactory.contract(staff[0].Id));}
        Test.startTest();HR_TestDataFactory.persist(contracts); Map<String,String> states=HR_ContractHandler.stages();
        Set<String> keys=new Set<String>();for(HR_Contract__c item:contracts){keys.add(String.valueOf(item.Id));}
        Assert.areEqual(contracts.size(),HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>keys,'action'=>HR_ConfigService.getText('AuditCreate')}).size());
        Id recordId=contracts[0].Id;
        try{HR_ContractHandler.transition(recordId,states.get('ContractSigned'));Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_EMP_ERR_TRANSITION,failure.getMessage());}
        HR_ContractHandler.transition(recordId,states.get('ContractActive'));HR_ContractHandler.transition(recordId,states.get('ContractSigned'));
        List<SObject> signed=HR_DynamicSelector.executeQuery('EnterpriseContract',new Map<String,Object>{'recordId'=>recordId});Assert.isFalse(signed.isEmpty());
        Assert.areEqual(Date.today(),signed[0].get(HR_Contract__c.HR_Signed_Date__c));Assert.areEqual(states.get('ContractSigned'),signed[0].get(HR_Contract__c.HR_Status__c));
        HR_ContractHandler.transition(recordId,states.get('ContractExpired'));
        List<SObject> history=HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(recordId)},'action'=>HR_ConfigService.getText('AuditUpdate')});
        Assert.areEqual(3,history.size());Boolean dated=false;for(SObject evidence:history){dated=dated||((String)evidence.get(HR_Audit_Log__c.HR_Field_Changes_JSON__c)).contains(HR_Contract__c.HR_Signed_Date__c.getDescribe().getName());}Assert.isTrue(dated);
        try{HR_ContractHandler.transition(null,states.get('ContractActive'));Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_EMP_ERR_TRANSITION,failure.getMessage());}Test.stopTest();
    }
}