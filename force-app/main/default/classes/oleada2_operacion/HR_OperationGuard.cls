public with sharing class HR_OperationGuard implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation) context.get('operation'), (List<SObject>) context.get('newRows'), (List<SObject>) context.get('oldRows'));
    }
    public void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows) {
        List<SObject> entries = newRows == null ? oldRows : newRows;
        for (SObject entry : entries) {
            if (entries.size()==1 && HR_TabletGateway.consumeWrite(operation,entry)) { continue; }
            if (operation == System.TriggerOperation.BEFORE_DELETE || !HR_Operations.isWriting(entry.getSObjectType())) {
                entry.addError(System.Label.HR_APR_ERR_DECISION);
            } else if(operation==System.TriggerOperation.BEFORE_UPDATE && entry.getSObjectType()==HR_Leave_Request__c.SObjectType && entry.Id==HR_TeamOperations.mailingLeave){
                ((HR_Leave_Request__c)entry).HR_Notification_Sent__c=true;
            }
        }
    }
}