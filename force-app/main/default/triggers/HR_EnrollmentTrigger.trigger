trigger HR_EnrollmentTrigger on HR_Course_Enrollment__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Course_Enrollment__c.SObjectType);
}