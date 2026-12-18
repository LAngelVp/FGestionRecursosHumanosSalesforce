trigger HR_DispatchTrigger on HR_Receipt_Dispatch__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Receipt_Dispatch__c.SObjectType);
}
