public with sharing class HR_AttendanceService {
    @AuraEnabled(cacheable=true) public static List<SObject> history() {
        return HR_DynamicSelector.executeQuery('EnterpriseAttendance',new Map<String,Object>{'employeeId'=>HR_Operations.identity().Id});
    }
    @TestVisible private static Datetime testClock;
    private static Datetime nowValue() { return testClock == null ? System.now() : testClock; }

    @AuraEnabled
    public static Id checkIn(Decimal latitude, Decimal longitude) {
        HR_Employee__c employee = HR_Operations.identity();
        List<SObject> shifts = HR_DynamicSelector.executeQuery('ShiftById', new Map<String,Object>{'shiftId' => employee.HR_Shift__c});
        if (shifts.isEmpty() || (latitude == null) != (longitude == null)) { throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK); }
        HR_Shift__c shift = (HR_Shift__c) shifts[0];
        Datetime stamp = nowValue(); Date workDate = stamp.date();
        if (shift.HR_Start_Time__c > shift.HR_End_Time__c && stamp.time() <= shift.HR_End_Time__c) { workDate = workDate.addDays(-1); }
        Datetime start = Datetime.newInstance(workDate, shift.HR_Start_Time__c);
        if (shift.HR_Tolerance_Minutes__c == null || shift.HR_Tolerance_Minutes__c < 0 || String.isBlank(shift.HR_Work_Days__c)
                || !shift.HR_Work_Days__c.split(';').contains(start.format('u'))) { throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK); }
        HR_Attendance_Log__c mark = new HR_Attendance_Log__c(HR_Employee__c = employee.Id, HR_Date__c = workDate, HR_Check_In__c = stamp,
            HR_Key__c = HR_Operations.key(employee.Id, workDate), HR_Open_Key__c = String.valueOf(employee.Id),
            HR_Status__c = HR_ConfigService.getText(stamp > start.addMinutes(shift.HR_Tolerance_Minutes__c.intValue()) ? 'AttendanceLate' : 'AttendanceOnTime'),
            HR_Source__c = HR_ConfigService.getText('AttendanceSource'), HR_Geo_Location__Latitude__s = latitude, HR_Geo_Location__Longitude__s = longitude);
        HR_Operations.save(mark, System.Label.HR_ASI_ERR_MARK); return mark.Id;
    }

    @AuraEnabled
    public static Id checkOut() {
        HR_Employee__c employee = HR_Operations.identity();
        List<SObject> open = HR_DynamicSelector.lockRows('OpenAttendance', new Map<String,Object>{'key' => String.valueOf(employee.Id)});
        Datetime stamp = nowValue();
        if (open.isEmpty() || stamp < ((HR_Attendance_Log__c) open[0]).HR_Check_In__c) { throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK); }
        HR_Attendance_Log__c change = new HR_Attendance_Log__c(Id = open[0].Id, HR_Open_Key__c = null, HR_Check_Out__c = stamp);
        HR_Operations.save(change, System.Label.HR_ASI_ERR_MARK); return change.Id;
    }
}