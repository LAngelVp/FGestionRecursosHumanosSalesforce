public with sharing class HR_LeaveDecisionAction {
    @InvocableMethod
    public static void record(List<HR_Leave_Request__c> entries) {
        if (!HR_Operations.isWriting(HR_Leave_Request__c.SObjectType)) { throw HR_Exception.invalidConfig(); }
        String approved = HR_ConfigService.getText('ApprovedStage'); String rejected = HR_ConfigService.getText('RejectedStage');
        String action = HR_ConfigService.getText('DecisionAction'); String change = HR_ConfigService.getText('AuditUpdate');
        String objectName = HR_Leave_Request__c.SObjectType.getDescribe().getName();
        String field = HR_Leave_Request__c.HR_Status__c.getDescribe().getName();
        List<SObject> evidence = new List<SObject>();
        for (HR_Leave_Request__c entry : entries) {
            if (entry.HR_Status__c == approved || entry.HR_Status__c == rejected) {
                evidence.add(new HR_Audit_Log__c(HR_Object_Name__c = objectName, HR_Record_Id__c = String.valueOf(entry.Id),
                    HR_Action__c = entry.HR_Status__c == approved ? action : change, HR_Timestamp__c = System.now(),
                    HR_Executed_By__c = UserInfo.getUserId(), HR_Field_Changes_JSON__c = JSON.serialize(new Map<String,String>{field => entry.HR_Status__c})));
            }
        }
        HR_AuditService.append(evidence);
    }
}