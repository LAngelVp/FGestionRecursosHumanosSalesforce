@isTest
private with sharing class HR_AuditGuard_Test {
    @isTest static void rejectsDirectMutationsEvenForInstaller() {
        List<HR_Employee__c> employees = HR_TestDataFactory.employees(1);
        HR_TestDataFactory.persist(employees);
        Set<String> keys = new Set<String>{String.valueOf(employees[0].Id)};
        List<SObject> evidence = HR_DynamicSelector.executeQuery('AuditByAction', new Map<String,Object>{
            'keys' => keys, 'action' => HR_ConfigService.getText('AuditCreate')});
        Assert.isFalse(evidence.isEmpty());
        HR_Audit_Log__c forged = (HR_Audit_Log__c) evidence[0].clone(false, false, false, false);
        forged.HR_Object_Name__c = HR_Employee__c.SObjectType.getDescribe().getName();
        List<Database.SaveResult> creates = Database.insert(new List<HR_Audit_Log__c>{forged}, false, AccessLevel.USER_MODE);
        Assert.isFalse(creates.isEmpty()); Assert.isFalse(creates[0].isSuccess());
        Assert.areEqual(System.Label.HR_AUD_ERR_IMMUTABLE, creates[0].getErrors()[0].getMessage());
        List<Database.SaveResult> edits = Database.update(evidence, false, AccessLevel.USER_MODE);
        Assert.isFalse(edits.isEmpty()); Assert.isFalse(edits[0].isSuccess());
        List<Database.DeleteResult> deletes = Database.delete(evidence, false, AccessLevel.USER_MODE);
        Assert.isFalse(deletes.isEmpty()); Assert.isFalse(deletes[0].isSuccess());
        Assert.areEqual(1, HR_DynamicSelector.executeQuery('AuditByAction', new Map<String,Object>{
            'keys' => keys, 'action' => HR_ConfigService.getText('AuditCreate')}).size());
    }
}