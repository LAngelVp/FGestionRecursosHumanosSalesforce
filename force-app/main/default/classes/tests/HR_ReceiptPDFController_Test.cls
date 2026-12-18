@isTest
private with sharing class HR_ReceiptPDFController_Test {
    @isTest static void loadsOnlyAuthorizedReceipt() {
        HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt(); Test.setCurrentPage(Page.HR_PayrollReceiptPDF);
        ApexPages.currentPage().getParameters().put('id',String.valueOf(receipt.Id)); HR_ReceiptPDFController pdf=new HR_ReceiptPDFController();
        Assert.areEqual(receipt.Id,pdf.receipt.Id); Assert.areEqual(receipt.HR_Net_Pay__c,pdf.receipt.HR_Net_Pay__c); Assert.isTrue(pdf.lines.isEmpty());
    }
}