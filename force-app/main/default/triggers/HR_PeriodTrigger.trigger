trigger HR_PeriodTrigger on HR_Payroll_Period__c (before insert,before update) {
    HR_TriggerDispatcher.run(HR_Payroll_Period__c.SObjectType);
}