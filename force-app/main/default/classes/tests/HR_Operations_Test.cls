@isTest
private with sharing class HR_Operations_Test {
    @isTest static void requiresExactlyOneLinkedEmployee() {
        denied(); List<HR_Employee__c> rows = HR_TestDataFactory.employees(2);
        for (HR_Employee__c employee : rows) { employee.HR_User__c = UserInfo.getUserId(); }
        HR_TestDataFactory.persist(new List<SObject>{rows[0]});Assert.areEqual(rows[0].Id,HR_Operations.identity().Id);
        Database.SaveResult duplicate=Database.insert(rows[1],false,AccessLevel.USER_MODE);Assert.isFalse(duplicate.isSuccess());Assert.areEqual(StatusCode.DUPLICATE_VALUE,duplicate.getErrors()[0].getStatusCode());
        try{HR_Operations.singleIdentity(new List<SObject>{rows[0],rows[1]});Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_GEN_ERR_IDENTITY,failure.getMessage());}
        Assert.isFalse(HR_Operations.isWriting(HR_Employee__c.SObjectType));
    }
    private static void denied() {
        try { HR_Operations.identity(); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_GEN_ERR_IDENTITY, failure.getMessage()); }
    }
}