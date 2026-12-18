@isTest
private with sharing class HR_PracticeCalculator_Test {
    @isTest static void refusesMissingFiscalYearAndInvalidBase() {
        HR_Payroll_Period__c period=HR_TestDataFactory.payrollPeriod('PayOpen'); period.HR_End_Date__c=period.HR_End_Date__c.addYears(1);
        try { new HR_PracticeCalculator().execute(new Map<String,Object>{'period'=>period,'bases'=>new Map<Id,Decimal>{UserInfo.getUserId()=>100}}); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage()); }
        try { new HR_PracticeCalculator().calculate(-1,HR_Payroll_Rule__mdt.getInstance('PracticeTax2026')); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage()); }
    }
}