@isTest
private with sharing class HR_TriggerDispatcher_Test {
    @isTest static void forwardsOneBulkContextToConfiguredTriggerHandler() {
        List<SObject> rows = HR_TestDataFactory.accounts(HR_TestDataFactory.BULK_SIZE);
        System.TriggerOperation operation = System.TriggerOperation.BEFORE_INSERT;
        String eventKey = Account.SObjectType.getDescribe().getName() + '.' + String.valueOf(operation);
        HR_RuntimeDispatcher.configured = new List<HR_Runtime_Handler__mdt>{
            HR_TestDataFactory.handler('Probe', eventKey, 1, HR_TestDataFactory.class)
        };
        HR_TriggerDispatcher.forward(Account.SObjectType, operation, rows, null, null, null);
        Assert.areEqual(operation, HR_TestDataFactory.lastOperation);
        Assert.areEqual(rows, HR_TestDataFactory.lastNewRows);
        Assert.isNull(HR_TestDataFactory.lastOldRows);
        Assert.isTrue(HR_TestDataFactory.lastContext.containsKey('newMap'));
        Assert.isTrue(HR_TestDataFactory.lastContext.containsKey('oldMap'));
    }

    @isTest static void rejectsNonTriggerAndMissingOperation() {
        try {
            HR_TriggerDispatcher.run(Account.SObjectType);
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(System.Label.HR_GEN_ERR_TRIGGER_CONTEXT, failure.getMessage());
        }
        try {
            HR_TriggerDispatcher.forward(Account.SObjectType, null, null, null, null, null);
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(System.Label.HR_GEN_ERR_TRIGGER_CONTEXT, failure.getMessage());
        }
    }
}