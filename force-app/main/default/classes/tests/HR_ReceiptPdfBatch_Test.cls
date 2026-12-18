@isTest
private with sharing class HR_ReceiptPdfBatch_Test {
    @isTest static void persistsVersionOnceUnderItsReceipt() {
        HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt(); HR_ReceiptPdfBatch batch=new HR_ReceiptPdfBatch(receipt.HR_Payroll_Period__c);
        List<SObject> scope=new List<SObject>(); for (SObject item : batch.start(null)) { scope.add(item); }
        Assert.areEqual(1,scope.size()); HR_ReceiptPdfBatch.fixture=Blob.valueOf('synthetic-document'); batch.execute(null,scope);
        String version=HR_PayrollData.receipt(receipt.Id,false).HR_File_Id__c; Assert.isNotNull(version);
        batch.execute(null,scope); batch.finish(null); Assert.areEqual(version,HR_PayrollData.receipt(receipt.Id,false).HR_File_Id__c);
    }
}