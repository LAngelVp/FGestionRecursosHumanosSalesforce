@isTest
private with sharing class HR_PayrollCalculationBatch_Test {
    @isTest static void bulkDeduplicatesPaidDatesAndPersistsConcepts() {
        HR_Payroll_Period__c period=HR_TestDataFactory.payrollPeriod('PayRunning'); List<HR_Employee__c> staff=HR_TestDataFactory.employees(HR_TestDataFactory.BULK_SIZE);
        for (HR_Employee__c person : staff) { person.HR_Current_Salary__c=3000; person.HR_Hire_Date__c=period.HR_Start_Date__c.addYears(-1); }
        HR_TestDataFactory.persist(staff); Date day=period.HR_Start_Date__c;
        HR_Operations.save(new HR_Attendance_Log__c(HR_Employee__c=staff[0].Id,HR_Date__c=day,HR_Check_Out__c=Datetime.newInstance(day,Time.newInstance(17,0,0,0))),System.Label.HR_ASI_ERR_MARK);
        HR_Operations.save(new HR_Leave_Request__c(HR_Employee__c=staff[0].Id,HR_Start_Date__c=day,HR_End_Date__c=day,
            HR_Status__c=HR_PayrollData.text('ApprovedStage'),HR_Leave_Type__c=HR_PayrollData.text('VacationKind')),System.Label.HR_VAC_ERR_BALANCE);
        Test.startTest(); new HR_PayrollCalculationBatch(period.Id).execute(null,staff); Test.stopTest();
        List<SObject> receipts=HR_PayrollData.window('PayrollReceipts',new Map<String,Object>{'periodId'=>period.Id}); Assert.areEqual(staff.size(),receipts.size());
        Boolean paid=false;
        for (SObject item : receipts) {
            HR_Payroll_Receipt__c receipt=(HR_Payroll_Receipt__c)item;
            if (receipt.HR_Employee__c==staff[0].Id) {
                Assert.areEqual(1,receipt.HR_Worked_Days__c); Assert.areEqual(100,receipt.HR_Total_Perceptions__c);
                Assert.areEqual(4.5,receipt.HR_Total_Deductions__c); Assert.areEqual(95.5,receipt.HR_Net_Pay__c); paid=true;
            } else { Assert.areEqual(0,receipt.HR_Net_Pay__c); }
        }
        Assert.isTrue(paid);
    }
}