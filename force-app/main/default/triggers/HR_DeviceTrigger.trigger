trigger HR_DeviceTrigger on HR_Kiosk_Device__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Kiosk_Device__c.SObjectType);
}
