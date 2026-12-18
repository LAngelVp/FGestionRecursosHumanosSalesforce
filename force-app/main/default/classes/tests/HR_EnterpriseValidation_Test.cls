@isTest
private with sharing class HR_EnterpriseValidation_Test {
    private static void rejected(SObject record,String expected) {
        try {HR_Operations.save(record,System.Label.HR_GEN_ERR_SAVE);Assert.fail();}
        catch(AuraHandledException failure){Assert.areEqual(expected,failure.getMessage());}
    }
    @isTest static void validatesStructureEmployeeTerminationAndVacancies() {
        HR_Position__c position=HR_TestDataFactory.position(null);position.HR_Min_Salary__c=100;position.HR_Max_Salary__c=90;
        rejected(position,System.Label.HR_ORG_ERR_BAND);position.HR_Max_Salary__c=100;HR_TestDataFactory.persist(new List<SObject>{position});
        HR_Job_Requisition__c vacancy=new HR_Job_Requisition__c(Name=position.Name,HR_Openings__c=0);rejected(vacancy,System.Label.HR_ATS_ERR_OPENINGS);
        vacancy.HR_Openings__c=1;vacancy.HR_Salary_Min__c=100;vacancy.HR_Salary_Max__c=99;rejected(vacancy,System.Label.HR_ATS_ERR_BAND);
        vacancy.HR_Salary_Max__c=100;HR_TestDataFactory.persist(new List<SObject>{vacancy});
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);HR_TestDataFactory.persist(staff);
        HR_Employee__c departure=new HR_Employee__c(Id=staff[0].Id,HR_Status__c=HR_ConfigService.getText('EmployeeOff'));
        rejected(departure,System.Label.HR_EMP_ERR_END_REQUIRED);departure.HR_Termination_Date__c=staff[0].HR_Hire_Date__c.addDays(-1);rejected(departure,System.Label.HR_EMP_ERR_END_ORDER);
        departure.HR_Termination_Date__c=staff[0].HR_Hire_Date__c;HR_Operations.save(departure,System.Label.HR_GEN_ERR_SAVE);
    }

    @isTest static void guardsDateAndAmountBoundariesIncludingNativeDml() {
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);HR_TestDataFactory.persist(staff);Date today=Date.today();
        HR_Contract__c contract=HR_TestDataFactory.contract(staff[0].Id);contract.HR_Start_Date__c=today;contract.HR_End_Date__c=today.addDays(-1);
        rejected(contract,System.Label.HR_EMP_ERR_CONTRACT_DATES);contract.HR_End_Date__c=today;HR_TestDataFactory.persist(new List<SObject>{contract});
        HR_Leave_Request__c leave=new HR_Leave_Request__c(HR_Employee__c=staff[0].Id,HR_Start_Date__c=today,HR_End_Date__c=today.addDays(-1));
        rejected(leave,System.Label.HR_VAC_ERR_DATES);leave.HR_End_Date__c=today;HR_Operations.save(leave,System.Label.HR_GEN_ERR_SAVE);
        HR_Payroll_Period__c period=HR_TestDataFactory.payrollPeriod('PayOpen');period.HR_End_Date__c=period.HR_Start_Date__c.addDays(-1);
        rejected(period,System.Label.HR_NOM_ERR_DATES);period.HR_End_Date__c=period.HR_Start_Date__c;period.HR_Payment_Date__c=period.HR_End_Date__c.addDays(-1);
        rejected(period,System.Label.HR_NOM_ERR_PAYMENT_DATE);period.HR_Payment_Date__c=period.HR_End_Date__c;HR_Operations.save(period,System.Label.HR_GEN_ERR_SAVE);
        HR_Training_Course__c course=HR_TestDataFactory.course(UserInfo.getUserId(),'Cupo y fechas');
        rejected(new HR_Training_Course__c(Id=course.Id,HR_Max_Capacity__c=0),System.Label.HR_CAP_ERR_CAPACITY);
        rejected(new HR_Training_Course__c(Id=course.Id,HR_Start_Date__c=today,HR_End_Date__c=today.addDays(-1)),System.Label.HR_CAP_ERR_DATES);
        HR_Operations.save(new HR_Training_Course__c(Id=course.Id,HR_Max_Capacity__c=1,HR_Start_Date__c=today,HR_End_Date__c=today),System.Label.HR_GEN_ERR_SAVE);
        HR_Performance_Review__c evaluation=new HR_Performance_Review__c(HR_Employee__c=staff[0].Id,HR_Cycle_Name__c='Ciclo',HR_Review_Type__c='90',HR_Period_Start__c=today,HR_Period_End__c=today.addDays(-1));
        try{HR_TalentService.saveReview(evaluation,new List<String>(),false);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_DES_ERR_DATES,failure.getMessage());}
        evaluation.HR_Period_End__c=today;Assert.isNotNull(HR_TalentService.saveReview(evaluation,new List<String>(),false));
    }
}