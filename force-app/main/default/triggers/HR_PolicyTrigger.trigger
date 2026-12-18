trigger HR_PolicyTrigger on HR_Policy_Config__c (before insert, before update, after insert, after update) {
    HR_TriggerDispatcher.run(HR_Policy_Config__c.SObjectType);
}
