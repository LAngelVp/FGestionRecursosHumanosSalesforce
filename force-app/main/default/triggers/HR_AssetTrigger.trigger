trigger HR_AssetTrigger on HR_Asset_Assignment__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Asset_Assignment__c.SObjectType);
}
