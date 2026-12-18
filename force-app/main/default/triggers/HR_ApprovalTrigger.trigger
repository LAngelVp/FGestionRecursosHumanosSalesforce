trigger HR_ApprovalTrigger on HR_Contract_Approval__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Contract_Approval__c.SObjectType);
}
