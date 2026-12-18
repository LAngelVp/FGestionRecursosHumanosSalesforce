trigger HR_ContractTrigger on HR_Contract__c (before insert, before update, after insert, after update) {
    HR_TriggerDispatcher.run(HR_Contract__c.SObjectType);
}