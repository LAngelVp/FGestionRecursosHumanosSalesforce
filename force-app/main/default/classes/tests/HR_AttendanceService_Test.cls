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
        List<SObject> historic=HR_TestDataFactory.byIds(HR_Attendance_Log__c.SObjectType,new Set<Id>{first},new List<Schema.SObjectField>{HR_Attendance_Log__c.HR_Worked_Hours__c});Assert.isFalse(historic.isEmpty());Assert.areEqual(8,((HR_Attendance_Log__c)historic[0]).HR_Worked_Hours__c);
        try { HR_AttendanceService.checkOut(); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_ASI_ERR_MARK, failure.getMessage()); }
        HR_AttendanceService.testClock = HR_AttendanceService.testClock.addHours(17);
        HR_AttendanceService.checkIn(0,0); marks = HR_DynamicSelector.executeQuery('OpenAttendance', bindings); Assert.isFalse(marks.isEmpty());
        Assert.areEqual(HR_ConfigService.getText('AttendanceLate'), ((HR_Attendance_Log__c) marks[0]).HR_Status__c);
        try { HR_AttendanceService.checkIn(0,null); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_ASI_ERR_GEO, failure.getMessage()); }
    }
    @isTest static void fourPunchesSubtractLunchAndRejectFifth(){
        HR_Branch__c site=HR_TestDataFactory.branch('DAY-TEST');HR_Shift__c shift=HR_TestDataFactory.shift(Time.newInstance(8,0,0,0),Time.newInstance(17,0,0,0));HR_TestDataFactory.persist(new List<SObject>{shift});
        HR_Employee__c employee=HR_TestDataFactory.activeEmployee(UserInfo.getUserId(),shift.Id,UserInfo.getUserId());HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=employee.Id,HR_Branch__c=site.Id)},false);String pin='527941';HR_PinService.resetPin(employee.Id,pin);
        Datetime start=Datetime.newInstanceGMT(Date.today(),Time.newInstance(14,0,0,0));List<Integer> offsets=new List<Integer>{0,240,285,540};List<String> events=new List<String>{System.Label.HR_ASI_LBL_ENTRY,System.Label.HR_ASI_LBL_LUNCH_OUT,System.Label.HR_ASI_LBL_LUNCH_IN,System.Label.HR_ASI_LBL_EXIT};
        Test.startTest();for(Integer index=0;index<events.size();index++){HR_AttendanceService.testClock=start.addMinutes(offsets[index]);Map<String,Object> result=HR_AttendanceService.kiosk(pin,site.Id,19.43,-99.13);Assert.areEqual(events[index],result.get('event'));Assert.areEqual(HR_AttendanceService.testClock,result.get('at'));Assert.areEqual(employee.HR_First_Name__c+' '+employee.HR_Last_Name__c,result.get('name'));}
        try{HR_AttendanceService.kiosk(pin,site.Id,19.43,-99.13);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_CLOSED,failure.getMessage());}
        List<SObject> rows=HR_DynamicSelector.executeQuery('KioskDay',new Map<String,Object>{'key'=>HR_Operations.key(employee.Id,Date.today())});Assert.areEqual(1,rows.size());HR_Attendance_Log__c record=(HR_Attendance_Log__c)rows[0];Assert.areEqual(start,record.HR_Check_In__c);Assert.areEqual(start.addMinutes(240),record.HR_Lunch_Out__c);Assert.areEqual(start.addMinutes(285),record.HR_Lunch_In__c);Assert.areEqual(start.addMinutes(540),record.HR_Check_Out__c);
        List<SObject> totals=HR_TestDataFactory.byIds(HR_Attendance_Log__c.SObjectType,new Set<Id>{record.Id},new List<Schema.SObjectField>{HR_Attendance_Log__c.HR_Worked_Hours__c,HR_Attendance_Log__c.HR_Open_Key__c});Assert.isFalse(totals.isEmpty());record=(HR_Attendance_Log__c)totals[0];Assert.areEqual(8.25,record.HR_Worked_Hours__c);Assert.isNull(record.HR_Open_Key__c);Test.stopTest();
    }
}