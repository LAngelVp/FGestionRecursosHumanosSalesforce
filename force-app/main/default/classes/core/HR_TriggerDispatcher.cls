public with sharing class HR_TriggerDispatcher {
    public static void run(Schema.SObjectType objectType) {
        if (!Trigger.isExecuting) {
            throw new HR_Exception(System.Label.HR_GEN_ERR_TRIGGER_CONTEXT);
        }
        forward(objectType, Trigger.operationType, Trigger.new, Trigger.old, Trigger.newMap, Trigger.oldMap);
    }

    @TestVisible
    private static void forward(Schema.SObjectType objectType, System.TriggerOperation operation,
            List<SObject> newRows, List<SObject> oldRows, Map<Id,SObject> newMap, Map<Id,SObject> oldMap) {
        if (objectType == null || operation == null) {
            throw new HR_Exception(System.Label.HR_GEN_ERR_TRIGGER_CONTEXT);
        }
        String eventKey = objectType.getDescribe().getName() + '.' + String.valueOf(operation);
        HR_RuntimeDispatcher.dispatchTrigger(eventKey, new Map<String,Object>{
            'newRows' => newRows, 'oldRows' => oldRows, 'newMap' => newMap, 'oldMap' => oldMap, 'operation' => operation
        });
    }
}