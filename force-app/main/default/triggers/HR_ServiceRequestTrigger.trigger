trigger HR_ServiceRequestTrigger on HR_Service_Request__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Service_Request__c.SObjectType);
}
