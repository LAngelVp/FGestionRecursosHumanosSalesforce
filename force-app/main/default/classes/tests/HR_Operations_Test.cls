@isTest
private with sharing class HR_Operations_Test {
    @isTest static void requiresExactlyOneLinkedEmployee() {
        denied(); List<HR_Employee__c> rows = HR_TestDataFactory.employees(2);
        for (HR_Employee__c employee : rows) { employee.HR_User__c = UserInfo.getUserId(); }
        HR_TestDataFactory.persist(rows); denied();
        Assert.isFalse(HR_Operations.isWriting(HR_Employee__c.SObjectType));
    }
    private static void denied() {
        try { HR_Operations.identity(); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_GEN_ERR_IDENTITY, failure.getMessage()); }
    }
}