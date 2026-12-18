@isTest
private with sharing class HR_AccrualService_Test {
    @isTest static void grantsTwoBandsToTwoHundredOnlyOnce() {
        List<HR_Employee__c> staff = HR_TestDataFactory.employees(HR_TestDataFactory.BULK_SIZE);
        for (Integer index = 0; index < staff.size(); index++) {
            staff[index].HR_Hire_Date__c = Date.today().addYears(index == 0 ? -5 : -1);
            staff[index].HR_Status__c = HR_ConfigService.getText('ActiveEmployee');
        }
        HR_TestDataFactory.persist(staff); Set<Id> ids = new Map<Id,HR_Employee__c>(staff).keySet();
        Test.startTest(); HR_AccrualService.anniversaries(new List<Id>(ids)); HR_AccrualService.anniversaries(new List<Id>(ids)); Test.stopTest();
        Set<String> keys = new Set<String>(); for (Id employee : ids) { keys.add(HR_Operations.key(employee,Date.today().year())); }
        Assert.areEqual(ids.size(),HR_DynamicSelector.executeQuery('BalancesByKeys',new Map<String,Object>{'keys' => keys}).size());
        for (Integer index = 0; index < 2; index++) {
            List<SObject> found = HR_DynamicSelector.executeQuery('BalanceByKey',new Map<String,Object>{'key' => HR_Operations.key(staff[index].Id,Date.today().year())});
            Assert.isFalse(found.isEmpty()); HR_Vacation_Balance__c account = (HR_Vacation_Balance__c) found[0];
            Assert.areEqual(HR_Vacation_Policy__mdt.getInstance(index == 0 ? 'PracticeSenior' : 'PracticeEarly').Entitled_Days__c,account.HR_Available_Days__c);
            Assert.areEqual(Date.newInstance(Date.today().year(),12,31),account.HR_Expiration_Date__c);
        }
    }
    @isTest static void doesNotAccrueBeforeAnniversary() {
        HR_Employee__c employee = HR_TestDataFactory.activeEmployee(UserInfo.getUserId(),null,UserInfo.getUserId());
        HR_AccrualService.accrue(new Set<Id>{employee.Id}, Date.today().addDays(-1));
        HR_AccrualService.accrue(new Set<Id>(),Date.today());
        Assert.areEqual(0,HR_VacationService.available());
    }
}