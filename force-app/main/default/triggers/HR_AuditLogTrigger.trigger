trigger HR_AuditLogTrigger on HR_Audit_Log__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Audit_Log__c.SObjectType);
}