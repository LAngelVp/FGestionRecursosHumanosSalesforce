trigger HR_LeaveTrigger on HR_Leave_Request__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Leave_Request__c.SObjectType);
}