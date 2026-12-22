trigger HR_DisciplineTrigger on HR_Disciplinary_Action__c (before insert, before update, before delete) {
    HR_TriggerDispatcher.run(HR_Disciplinary_Action__c.SObjectType);
}
