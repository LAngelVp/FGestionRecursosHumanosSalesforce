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
    private static void persistedPenalty(Boolean fixed){
        HR_Payroll_Period__c period=HR_TestDataFactory.payrollPeriod('PayRunning',3);HR_Policy_Config__c rules=HR_PolicyService.defaults(period.HR_Country_Code__c);rules.HR_Tardies_Per_Absence__c=3;rules.HR_Absence_Penalty_Value__c=fixed ? 18 : 25;if(fixed){rules.HR_Absence_Penalty_Type__c=HR_PolicyService.token('fixed');}HR_PolicyService.savePolicy(period.HR_Country_Code__c,rules);
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);staff[0].HR_Current_Salary__c=3000;staff[0].HR_Hire_Date__c=period.HR_Start_Date__c.addYears(-1);HR_TestDataFactory.persist(staff);List<SObject> marks=new List<SObject>();for(Integer index=0;index<4;index++){Date day=period.HR_Start_Date__c.addDays(index);marks.add(new HR_Attendance_Log__c(HR_Employee__c=staff[0].Id,HR_Key__c=HR_Operations.key(staff[0].Id,day),HR_Date__c=day,HR_Check_In__c=Datetime.newInstance(day,Time.newInstance(9,0,0,0)),HR_Check_Out__c=Datetime.newInstance(day,Time.newInstance(17,0,0,0)),HR_Status__c=HR_PolicyService.token(index==3?'absent':'late')));}HR_Operations.saveAll(marks,System.Label.HR_ASI_ERR_MARK);
        Test.startTest();new HR_PayrollCalculationBatch(period.Id).execute(null,staff);Test.stopTest();List<SObject> receipts=HR_PayrollData.window('PayrollReceipts',new Map<String,Object>{'periodId'=>period.Id});Assert.areEqual(1,receipts.size());List<SObject> lines=HR_PayrollData.window('ReceiptLines',new Map<String,Object>{'receiptId'=>receipts[0].Id});Integer count=0;for(SObject item:lines){HR_Payroll_Line__c line=(HR_Payroll_Line__c)item;if(line.HR_Concept_Name__c==System.Label.HR_NOM_LBL_PENALTY){Assert.areEqual(fixed ? 36 : 50,line.HR_Total_Amount__c);Assert.areEqual(HR_ConfigService.getText('PayDeduction'),line.HR_Line_Type__c);count++;}}Assert.areEqual(1,count);
    }
    @isTest static void postsFixedPenalty(){persistedPenalty(true);}
    @isTest static void postsPercentagePenalty(){persistedPenalty(false);}
}