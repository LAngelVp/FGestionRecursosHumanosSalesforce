@isTest
private with sharing class HR_PayrollConsoleController_Test {
    @isTest static void launchesActualBatchAndPreventsDuplicateClose() {
        HR_Payroll_Period__c period=HR_TestDataFactory.payrollPeriod('PayOpen'); List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);
        staff[0].HR_Hire_Date__c=period.HR_Start_Date__c; HR_TestDataFactory.persist(staff);
        Assert.areEqual(HR_PayrollData.text('PayOpen'),HR_PayrollConsoleController.status(period.Id).get('stage'));
        try { HR_PayrollConsoleController.receipts(period.Id); Assert.fail(); } catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage()); }
        Test.startTest(); Id job=HR_PayrollConsoleController.start(period.Id); Assert.isNotNull(job);
        try { HR_PayrollConsoleController.start(period.Id); Assert.fail(); } catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage()); }
        Test.stopTest(); Map<String,Object> state=HR_PayrollConsoleController.status(period.Id);
        Assert.areEqual(HR_PayrollData.text('PayCalculated'),state.get('stage')); Assert.areEqual('Completed',state.get('job'));
        Assert.areEqual(1,HR_PayrollConsoleController.receipts(period.Id).size());
    }
}