@isTest
private with sharing class HR_PayrollStampQueueable_Test {
    private static void runCase(String providerName,Integer status,Boolean expected) {
        HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt(); Boolean bank=providerName=='BankProvider';
        if (bank) { HR_PayrollData.write(new List<SObject>{new HR_Payroll_Receipt__c(Id=receipt.Id,HR_Stamp_Status__c=HR_PayrollData.text('PayStamped'))},false); }
        try { HR_PayrollStampQueueable.submit(receipt.Id,bank); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_INT_ERR_PROVIDER,failure.getMessage()); }
        HR_Integration_Config__mdt provider=HR_TestDataFactory.activeProvider(providerName); HR_IntegrationService.fixture=provider;
        HR_TestDataFactory.PayrollMock mock=new HR_TestDataFactory.PayrollMock(provider,receipt,status); Test.setMock(HttpCalloutMock.class,mock);
        Test.startTest(); HR_PayrollStampQueueable work=new HR_PayrollStampQueueable(receipt.Id,provider.Provider_Key__c); work.execute(null); work.execute(null); Test.stopTest();
        List<SObject> evidence=HR_DynamicSelector.executeQuery('ProviderEvent',new Map<String,Object>{'eventKey'=>provider.Provider_Key__c+':'+receipt.HR_Key__c});
        Assert.areEqual(1,evidence.size()); Assert.isFalse(evidence.isEmpty()); Assert.areEqual(expected,((HR_Integration_Log__c)evidence[0]).HR_Success__c);
        Assert.areEqual(1,mock.calls);
        if (!bank) {
            HR_Payroll_Receipt__c updated=HR_PayrollData.receipt(receipt.Id,false);
            Assert.areEqual(HR_PayrollData.text(expected?'PayStamped':'PayStampError'),updated.HR_Stamp_Status__c);
            Assert.areEqual(expected?'test-reference':null,updated.HR_Fiscal_UUID__c);
        }
    }
    @isTest static void mockStampsOnce() { runCase('StampProvider',201,true); }
    @isTest static void failedStampDoesNotCreateFiscalReference() { runCase('StampProvider',422,false); }
    @isTest static void mockBankUsesIndependentIdempotencyKey() { runCase('BankProvider',200,true); }
}