@isTest
private with sharing class HR_PeopleAnalytics_Test {
    @isTest static void initialCohortIncludesExitsButExcludesMissingAndFutureHires() {
        Date today = Date.today(); Date boundary = Date.newInstance(today.year(), 1, 1);
        List<HR_Employee__c> staff = HR_TestDataFactory.employees(4);
        staff[0].HR_Hire_Date__c = boundary.addYears(-1); staff[0].HR_Termination_Date__c = boundary;
        staff[1].HR_Hire_Date__c = boundary; staff[2].HR_Hire_Date__c = today.addDays(1); staff[3].HR_Hire_Date__c = null;
        HR_TestDataFactory.persist(staff);
        List<SObject> rows = HR_DynamicSelector.executeQuery('EmployeeAnalytics', new Map<String,Object>{'ids' => new Map<Id,HR_Employee__c>(staff).keySet()});
        Map<Id,SObject> measured = new Map<Id,SObject>(rows); Assert.areEqual(staff.size(), measured.size());
        Assert.areEqual(100, measured.get(staff[0].Id).get(HR_Employee__c.HR_Cohort_Exit__c));
        Assert.areEqual(staff[0].HR_Hire_Date__c.daysBetween(boundary), measured.get(staff[0].Id).get(HR_Employee__c.HR_Tenure_Days__c));
        Assert.areEqual(0, measured.get(staff[1].Id).get(HR_Employee__c.HR_Cohort_Exit__c));
        Assert.areEqual(boundary.daysBetween(today), measured.get(staff[1].Id).get(HR_Employee__c.HR_Tenure_Days__c));
        for (Id excluded : new Set<Id>{staff[2].Id, staff[3].Id}) {
            Assert.isNull(measured.get(excluded).get(HR_Employee__c.HR_Cohort_Exit__c));
            Assert.isNull(measured.get(excluded).get(HR_Employee__c.HR_Tenure_Days__c));
        }
    }

    @isTest static void absenceUsesClassifiedMarksOnly() {
        HR_Employee__c employee = HR_TestDataFactory.activeEmployee(UserInfo.getUserId(), null, UserInfo.getUserId());
        HR_Attendance_Log__c absent = new HR_Attendance_Log__c(HR_Employee__c = employee.Id, HR_Status__c = HR_ConfigService.getText('AbsentStatus'));
        HR_Attendance_Log__c present = new HR_Attendance_Log__c(HR_Employee__c = employee.Id, HR_Status__c = HR_ConfigService.getText('AttendanceOnTime'));
        HR_Attendance_Log__c unclassified = new HR_Attendance_Log__c(HR_Employee__c = employee.Id);
        HR_Operations.save(absent, System.Label.HR_ASI_ERR_MARK); HR_Operations.save(present, System.Label.HR_ASI_ERR_MARK);
        HR_Operations.save(unclassified, System.Label.HR_ASI_ERR_MARK);
        List<SObject> rows = HR_DynamicSelector.executeQuery('AttendanceAnalytics', new Map<String,Object>{'ids' => new Set<Id>{absent.Id,present.Id,unclassified.Id}});
        Map<Id,SObject> results = new Map<Id,SObject>(rows);
        Assert.areEqual(100, results.get(absent.Id).get(HR_Attendance_Log__c.HR_Absence_Rate__c));
        Assert.areEqual(0, results.get(present.Id).get(HR_Attendance_Log__c.HR_Absence_Rate__c));
        Assert.isNull(results.get(unclassified.Id).get(HR_Attendance_Log__c.HR_Absence_Rate__c));
    }

    @isTest static void payrollCostKeepsDepartmentAtCalculationAndExcludesUnfinishedPeriods() {
        HR_Payroll_Period__c period = HR_TestDataFactory.payrollPeriod('PayRunning');
        HR_Department__c initial = HR_TestDataFactory.department('Inicial'); HR_Department__c later = HR_TestDataFactory.department('Posterior');
        HR_TestDataFactory.persist(new List<SObject>{initial,later});
        List<HR_Employee__c> staff = HR_TestDataFactory.employees(1);
        staff[0].HR_Department__c = initial.Id; staff[0].HR_Hire_Date__c = period.HR_Start_Date__c;
        HR_TestDataFactory.persist(staff);
        HR_Operations.save(new HR_Attendance_Log__c(HR_Employee__c = staff[0].Id, HR_Date__c = period.HR_Start_Date__c,
            HR_Check_Out__c = Datetime.newInstance(period.HR_Start_Date__c, Time.newInstance(17,0,0,0))), System.Label.HR_ASI_ERR_MARK);
        new HR_PayrollCalculationBatch(period.Id).execute(null, staff);
        List<SObject> receipts = HR_DynamicSelector.executeQuery('PayrollReceipts', new Map<String,Object>{'periodId' => period.Id});
        Assert.areEqual(1, receipts.size()); Assert.isFalse(receipts.isEmpty());
        Map<String,Object> filter = new Map<String,Object>{'ids' => new Set<Id>{receipts[0].Id}};
        List<SObject> pending = HR_DynamicSelector.executeQuery('CostAnalytics', filter); Assert.isFalse(pending.isEmpty());
        Assert.isNull(pending[0].get(HR_Payroll_Receipt__c.HR_Recognized_Cost__c));
        HR_PayrollData.write(new List<SObject>{new HR_Payroll_Period__c(Id = period.Id, HR_Status__c = HR_ConfigService.getText('PayCalculated'))}, false);
        HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id = staff[0].Id, HR_Department__c = later.Id)}, false);
        List<SObject> calculated = HR_DynamicSelector.executeQuery('CostAnalytics', filter); Assert.isFalse(calculated.isEmpty());
        Decimal gross = (Decimal) receipts[0].get(HR_Payroll_Receipt__c.HR_Total_Perceptions__c); Assert.isTrue(gross > 0);
        Assert.areEqual(gross, calculated[0].get(HR_Payroll_Receipt__c.HR_Recognized_Cost__c));
        Assert.areEqual(initial.Id, calculated[0].get(HR_Payroll_Receipt__c.HR_Department__c));
    }
}