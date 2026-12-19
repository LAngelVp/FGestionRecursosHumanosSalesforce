public with sharing class HR_AuditGuard implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation) context.get('operation'), (List<SObject>) context.get('newRows'), (List<SObject>) context.get('oldRows'));
    }

    public void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows) {
        if (operation == System.TriggerOperation.BEFORE_INSERT && HR_AuditService.isAppending) {
            return;
        }
        List<SObject> rejected = newRows == null ? oldRows : newRows;
        if (rejected.size()==1 && operation==System.TriggerOperation.BEFORE_INSERT && HR_TabletGateway.consumeWrite(operation,rejected[0])) { return; }
        for (SObject record : rejected) {
            record.addError(System.Label.HR_AUD_ERR_IMMUTABLE);
        }
    }
}