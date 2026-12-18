public with sharing class HR_ReceiptPDFController {
    public HR_Payroll_Receipt__c receipt { get; private set; }
    public List<SObject> lines { get; private set; }
    public HR_ReceiptPDFController() {
        HR_PayrollData.authorize(); Id recordId=Id.valueOf(ApexPages.currentPage().getParameters().get('id'));
        receipt=HR_PayrollData.receipt(recordId,false);
        if (HR_PayrollData.period(receipt.HR_Payroll_Period__c,false).HR_Status__c!=HR_PayrollData.text('PayCalculated')) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); }
        lines=HR_PayrollData.window('ReceiptLines',new Map<String,Object>{'receiptId'=>recordId});
    }
}