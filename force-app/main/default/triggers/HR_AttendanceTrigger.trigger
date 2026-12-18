trigger HR_AttendanceTrigger on HR_Attendance_Log__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Attendance_Log__c.SObjectType);
}