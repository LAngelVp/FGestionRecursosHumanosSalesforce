@isTest
private with sharing class HR_EmployeeHandler_Test {
    private static List<SObject> audit(Set<String> keys, String actionKey) {
        return HR_DynamicSelector.executeQuery('AuditByAction', new Map<String,Object>{'keys' => keys, 'action' => HR_ConfigService.getText(actionKey)});
    }

    private static void updateRows(List<HR_Employee__c> rows) {
        List<Database.SaveResult> results = Database.update(rows, false, AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) {
            Assert.isTrue(result.isSuccess(), JSON.serialize(result.getErrors()));
        }
    }

    @isTest static void auditsBulkLifecycleAndPreservesPreviousSalaries() {
        List<HR_Employee__c> rows = HR_TestDataFactory.employees(HR_TestDataFactory.BULK_SIZE);
        Test.startTest();
        HR_TestDataFactory.persist(rows);
        Set<String> keys = new Set<String>();
        Set<Id> ids = new Set<Id>();
        for (HR_Employee__c row : rows) {
            keys.add(String.valueOf(row.Id)); ids.add(row.Id);
            row.HR_First_Name__c = 'Nuevo';
        }
        Assert.areEqual(rows.size(), audit(keys, 'AuditCreate').size());
        updateRows(rows);
        Assert.isTrue(audit(keys, 'AuditUpdate').isEmpty());
        for (HR_Employee__c row : rows) {
            row.HR_Current_Salary__c = 150; row.HR_Bank_Account__c = 'private-test-value';
        }
        updateRows(rows);
        List<SObject> changes = audit(keys, 'AuditUpdate');
        Assert.areEqual(rows.size(), changes.size());
        Set<String> seen = new Set<String>();
        for (SObject entry : changes) {
            HR_Audit_Log__c evidence = (HR_Audit_Log__c) entry;
            seen.add(evidence.HR_Record_Id__c);
            List<String> names = (List<String>) JSON.deserialize(evidence.HR_Field_Changes_JSON__c, List<String>.class);
            Assert.areEqual(new Set<String>{HR_Employee__c.HR_Bank_Account__c.getDescribe().getName(),
                HR_Employee__c.HR_Current_Salary__c.getDescribe().getName()}, new Set<String>(names));
            Assert.areEqual(UserInfo.getUserId(), evidence.HR_Executed_By__c);
        }
        Assert.areEqual(keys, seen);
        List<SObject> history = HR_DynamicSelector.executeQuery('SalaryByEmployee', new Map<String,Object>{'employees' => ids});
        Assert.areEqual(rows.size(), history.size());
        for (SObject entry : history) {
            HR_Salary_History__c change = (HR_Salary_History__c) entry;
            Assert.areEqual(100, change.HR_Previous_Salary__c); Assert.areEqual(150, change.HR_New_Salary__c);
            Assert.isNull(change.HR_Approved_By__c);
        }
        List<Database.DeleteResult> deletes = Database.delete(rows, false, AccessLevel.USER_MODE);
        for (Database.DeleteResult result : deletes) { Assert.isTrue(result.isSuccess(), JSON.serialize(result.getErrors())); }
        Assert.areEqual(rows.size(), audit(keys, 'AuditDelete').size());
        Test.stopTest();
    }

    @isTest static void rejectsDuplicateTaxKeyAndMissingTriggerRoute() {
        List<HR_Employee__c> rows = HR_TestDataFactory.employees(2);
        HR_TestDataFactory.persist(new List<SObject>{rows[0]}); rows[1].HR_Tax_ID__c = rows[0].HR_Tax_ID__c;
        List<Database.SaveResult> duplicate = Database.insert(new List<HR_Employee__c>{rows[1]}, false, AccessLevel.USER_MODE);
        Assert.isFalse(duplicate.isEmpty()); Assert.isFalse(duplicate[0].isSuccess());
        Assert.areEqual(StatusCode.DUPLICATE_VALUE, duplicate[0].getErrors()[0].getStatusCode());
        HR_RuntimeDispatcher.configured = new List<HR_Runtime_Handler__mdt>();
        try {
            HR_RuntimeDispatcher.dispatchTrigger('MISSING.TRIGGER', new Map<String,Object>()); Assert.fail();
        } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG, failure.getMessage()); }
    }
}