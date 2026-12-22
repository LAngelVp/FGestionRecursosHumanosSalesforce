trigger HR_PolicyAckTrigger on HR_Policy_Ack__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Policy_Ack__c.SObjectType);
}
