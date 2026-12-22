trigger HR_VacationRuleTrigger on HR_Vacation_Policy_Rule__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Vacation_Policy_Rule__c.SObjectType);
}
