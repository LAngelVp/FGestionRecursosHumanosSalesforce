@isTest
private with sharing class HR_PeriodGuard_Test {
    @isTest static void onlyCalculatedPeriodWithArchivedReceiptsMayClose() {
        HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt();Id period=receipt.HR_Payroll_Period__c;String closed=HR_ConfigService.getText('PayClosed');
        List<Database.SaveResult> bypass=Database.update(new List<HR_Payroll_Period__c>{new HR_Payroll_Period__c(Id=period,HR_Status__c=closed)},false,AccessLevel.USER_MODE);
        Assert.isFalse(bypass.isEmpty());Assert.isFalse(bypass[0].isSuccess());
        try{HR_PayrollConsoleController.closePeriod(period);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage());}
        HR_ReceiptPdfBatch.fixture=Blob.valueOf('private-fixture');new HR_ReceiptPdfBatch(period).execute(null,HR_PayrollConsoleController.receipts(period));
        Map<String,Object> before=HR_PayrollConsoleController.summary(period);Assert.areEqual(1,before.get('count'));Assert.areEqual(true,before.get('canClose'));
        HR_PayrollConsoleController.closePeriod(period);Map<String,Object> after=HR_PayrollConsoleController.summary(period);Assert.areEqual(closed,after.get('stage'));Assert.areEqual(false,after.get('canClose'));
        Assert.areEqual(1,HR_PayrollConsoleController.receipts(period).size());Assert.isTrue(HR_PayrollConsoleController.concepts(receipt.Id).isEmpty());
        try{HR_PayrollConsoleController.closePeriod(period);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage());}
        Assert.areEqual(1,HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(period)},'action'=>HR_ConfigService.getText('PayRunAction')}).size());
    }
}