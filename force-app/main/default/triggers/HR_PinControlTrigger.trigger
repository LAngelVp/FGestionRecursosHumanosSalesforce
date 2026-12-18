trigger HR_PinControlTrigger on HR_Pin_Control__c (before insert,before update,before delete) {
    HR_TriggerDispatcher.run(HR_Pin_Control__c.SObjectType);
}