@isTest
private with sharing class HR_StampConfirmation_Test {
    @isTest static void refusesUncorrelatedReference() {
        HR_IntegrationService.fixture=HR_TestDataFactory.activeProvider('StampProvider');
        try { new HR_StampConfirmation().execute(new Map<String,Object>{'event'=>'missing','reference'=>'missing','receiptKey'=>'missing'}); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_INT_ERR_PROVIDER,failure.getMessage()); }
        Assert.areEqual(0,Limits.getDmlRows());
    }
}