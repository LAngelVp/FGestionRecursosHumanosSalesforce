@isTest
private with sharing class HR_OperationGuard_Test {
    @isTest static void directMarksAreDeniedWithoutWritingScope() {
        HR_Employee__c employee = HR_TestDataFactory.activeEmployee(UserInfo.getUserId(), null, UserInfo.getUserId());
        HR_Attendance_Log__c row = new HR_Attendance_Log__c(HR_Employee__c = employee.Id);
        List<Database.SaveResult> results = Database.insert(new List<HR_Attendance_Log__c>{row}, false, AccessLevel.USER_MODE);
        Assert.isFalse(results.isEmpty()); Assert.isFalse(results[0].isSuccess());
        Assert.areEqual(System.Label.HR_APR_ERR_DECISION, results[0].getErrors()[0].getMessage());
    }
}