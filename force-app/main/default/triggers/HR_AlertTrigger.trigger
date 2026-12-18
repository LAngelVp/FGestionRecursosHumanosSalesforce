trigger HR_AlertTrigger on HR_Contract_Alert__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Contract_Alert__c.SObjectType);
}
