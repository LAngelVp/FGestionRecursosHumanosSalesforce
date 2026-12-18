@isTest
private with sharing class HR_AttendanceService_Test {
    @isTest static void enforcesSingleOpenMarkAndOvernightExit() {
        HR_Shift__c shift = HR_TestDataFactory.shift(Time.newInstance(22,0,0,0), Time.newInstance(6,0,0,0));
        HR_TestDataFactory.persist(new List<SObject>{shift});
        HR_Employee__c employee = HR_TestDataFactory.activeEmployee(UserInfo.getUserId(), shift.Id, UserInfo.getUserId());
        HR_AttendanceService.testClock = Datetime.newInstance(Date.today(), shift.HR_Start_Time__c);
        Id first = HR_AttendanceService.checkIn(null, null);
        Map<String,Object> bindings = new Map<String,Object>{'key' => String.valueOf(employee.Id)};
        List<SObject> marks = HR_DynamicSelector.executeQuery('OpenAttendance', bindings); Assert.isFalse(marks.isEmpty());
        Assert.areEqual(HR_ConfigService.getText('AttendanceOnTime'), ((HR_Attendance_Log__c) marks[0]).HR_Status__c);
        try { HR_AttendanceService.checkIn(null, null); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_ASI_ERR_MARK, failure.getMessage()); }
        HR_AttendanceService.testClock = HR_AttendanceService.testClock.addHours(8);
        Assert.areEqual(first, HR_AttendanceService.checkOut());
        try { HR_AttendanceService.checkOut(); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_ASI_ERR_MARK, failure.getMessage()); }
        HR_AttendanceService.testClock = HR_AttendanceService.testClock.addHours(17);
        HR_AttendanceService.checkIn(0,0); marks = HR_DynamicSelector.executeQuery('OpenAttendance', bindings); Assert.isFalse(marks.isEmpty());
        Assert.areEqual(HR_ConfigService.getText('AttendanceLate'), ((HR_Attendance_Log__c) marks[0]).HR_Status__c);
        try { HR_AttendanceService.checkIn(0,null); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_ASI_ERR_MARK, failure.getMessage()); }
    }
}