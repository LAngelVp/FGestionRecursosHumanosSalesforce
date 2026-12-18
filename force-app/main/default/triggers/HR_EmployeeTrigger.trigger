trigger HR_EmployeeTrigger on HR_Employee__c (before insert, after insert, before update, after update, after delete) {
    HR_TriggerDispatcher.run(HR_Employee__c.SObjectType);
}