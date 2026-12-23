trigger HR_EmployeePolicyAckTrigger on HR_Employee_Policy_Ack__c (before insert, after insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Employee_Policy_Ack__c.SObjectType);
}