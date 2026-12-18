trigger HR_ReviewTrigger on HR_Performance_Review__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Performance_Review__c.SObjectType);
}