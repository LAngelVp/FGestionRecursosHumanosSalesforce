trigger HR_CompanyPolicyTrigger on HR_Company_Policy__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Company_Policy__c.SObjectType);
}
