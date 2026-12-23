public with sharing class HR_RuntimeDispatcher {
    @TestVisible private static List<HR_Runtime_Handler__mdt> configured;

    public static void dispatch(String eventKey, Map<String,Object> context) {
        dispatchChain(eventKey, context, false);
    }

    public static void dispatchTrigger(String eventKey, Map<String,Object> context) {
        dispatchChain(eventKey, context, true);
    }

    private static void dispatchChain(String eventKey, Map<String,Object> context, Boolean triggerOnly) {
        if (String.isBlank(eventKey) || context == null) {
            throw HR_Exception.invalidConfig();
        }
        List<HR_Runtime_Handler__mdt> entries = configured == null ? HR_Runtime_Handler__mdt.getAll().values() : configured;
        List<HR_Runtime_Handler__mdt> handlers = new List<HR_Runtime_Handler__mdt>();
        String local=HR_NamespaceUtil.localEvent(eventKey);
        for (HR_Runtime_Handler__mdt entry : entries) {
            if (entry.Is_Active__c == true && HR_NamespaceUtil.localEvent(entry.Event_Key__c) == local) {
                if (entry.Execution_Order__c == null || String.isBlank(entry.Apex_Class_Name__c)) {
                    throw HR_Exception.invalidConfig();
                }
                handlers.add(entry);
            }
        }
        if (triggerOnly && handlers.isEmpty()) {
            throw HR_Exception.invalidConfig();
        }
        handlers.sort(new HR_RuntimeOrderComparator());
        for (HR_Runtime_Handler__mdt entry : handlers) {
            Type implementation = HR_NamespaceUtil.implementation(entry.Apex_Class_Name__c);
            if (implementation == null) {
                throw new HR_Exception(System.Label.HR_GEN_ERR_HANDLER_NOT_FOUND);
            }
            Object handler;
            try {
                handler = implementation.newInstance();
            } catch (Exception failure) {
                throw new HR_Exception(System.Label.HR_GEN_ERR_HANDLER_INVALID);
            }
            if (!(handler instanceof HR_IRuntimeHandler) || (triggerOnly && !(handler instanceof HR_ITriggerHandler))) {
                throw new HR_Exception(System.Label.HR_GEN_ERR_HANDLER_INVALID);
            }
            ((HR_IRuntimeHandler) handler).execute(context);
        }
    }
}