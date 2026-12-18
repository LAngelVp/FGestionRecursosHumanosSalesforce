@isTest
private with sharing class HR_AuditService_Test {
    @isTest static void recordsFieldNamesNotValuesIncludingCaseChanges() {
        List<SObject> rows = HR_TestDataFactory.accounts(2);
        rows[1].put(Account.Name, ((String) rows[0].get(Account.Name)).toLowerCase());
        List<Schema.SObjectField> tracked = new List<Schema.SObjectField>{Account.Name, Account.Phone};
        List<String> expected = new List<String>{Account.Name.getDescribe().getName()};
        Assert.areEqual(expected, HR_AuditService.changedFields(null, rows[0], tracked));
        Assert.areEqual(expected, HR_AuditService.changedFields(rows[0], rows[1], tracked));
        Assert.isTrue(HR_AuditService.changedFields(rows[0], rows[0], tracked).isEmpty());
        try {
            HR_AuditService.changedFields(null, null, tracked);
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(System.Label.HR_AUD_ERR_APPEND, failure.getMessage());
        }
    }

    @isTest static void persistsBulkEvidenceAndRejectsUpdates() {
        HR_AuditService.testTarget = Account.SObjectType;
        List<SObject> rows = HR_TestDataFactory.accounts(HR_TestDataFactory.BULK_SIZE);
        Test.startTest();
        HR_AuditService.append(rows);
        Assert.areEqual(HR_TestDataFactory.BULK_SIZE, HR_DynamicSelector.executePlan(HR_TestDataFactory.accountPlan(), null).size());
        rejected(rows);
        Assert.isFalse(HR_AuditService.isAppending);
        Test.stopTest();
    }

    @isTest static void revertsEvenIfCallerCatchesPartialFailure() {
        HR_AuditService.testTarget = Account.SObjectType;
        List<SObject> rows = HR_TestDataFactory.accounts(2);
        rows[1].put(Account.Name, null);
        rejected(rows);
        Assert.isFalse(HR_AuditService.isAppending);
        Assert.isTrue(HR_DynamicSelector.executePlan(HR_TestDataFactory.accountPlan(), null).isEmpty());
    }

    @isTest static void disallowsWrongObjectBeforeInsertion() {
        HR_AuditService.append(new List<SObject>());
        rejected(null);
        rejected(HR_TestDataFactory.accounts(1));
        Assert.areEqual(0, Limits.getDmlRows());
    }

    private static void rejected(List<SObject> rows) {
        try {
            HR_AuditService.append(rows);
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(System.Label.HR_AUD_ERR_APPEND, failure.getMessage());
        }
    }
}