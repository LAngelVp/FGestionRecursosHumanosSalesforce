@isTest
public with sharing class HR_RuntimeDispatcher_Test implements HR_IRuntimeHandler {
    public void execute(Map<String,Object> context) {
        ((List<String>) context.get('trace')).add(HR_RuntimeDispatcher_Test.class.getName());
    }

    @isTest static void ordersActiveStepsAndSharesContextWithoutQueries() {
        String eventKey = 'TEST.RUNTIME';
        HR_Runtime_Handler__mdt later = HR_TestDataFactory.handler('Later', eventKey, 2, HR_RuntimeDispatcher_Test.class);
        HR_Runtime_Handler__mdt earlier = HR_TestDataFactory.handler('Earlier', eventKey, 1, HR_TestDataFactory.class);
        HR_Runtime_Handler__mdt off = HR_TestDataFactory.handler('Disabled', eventKey, 1, HR_RuntimeDispatcher_Test.class);
        off.Is_Active__c = false;
        HR_Runtime_Handler__mdt other = HR_TestDataFactory.handler('Unrelated', 'TEST.OTHER', 1, HR_RuntimeDispatcher_Test.class);
        List<String> trace = new List<String>();
        Map<String,Object> context = new Map<String,Object>{'trace' => trace};
        Integer beforeCount = Limits.getQueries();
        HR_RuntimeDispatcher.dispatch('TEST.NOT_CONFIGURED', context);
        Assert.isTrue(trace.isEmpty());
        HR_RuntimeDispatcher.configured = new List<HR_Runtime_Handler__mdt>{later, off, other, earlier};
        HR_RuntimeDispatcher.dispatch(eventKey, context);
        Assert.areEqual(new List<String>{HR_TestDataFactory.class.getName(), HR_RuntimeDispatcher_Test.class.getName()}, trace);
        Assert.areEqual(beforeCount, Limits.getQueries());
    }

    @isTest static void failsClosedForBrokenRegistrations() {
        HR_Runtime_Handler__mdt entry = HR_TestDataFactory.handler('Broken', 'TEST.RUNTIME', 1, HR_ConfigService.class);
        HR_RuntimeDispatcher.configured = new List<HR_Runtime_Handler__mdt>{entry};
        rejected(entry.Event_Key__c, false, System.Label.HR_GEN_ERR_HANDLER_INVALID);
        entry.Apex_Class_Name__c = HR_IRuntimeHandler.class.getName();
        rejected(entry.Event_Key__c, false, System.Label.HR_GEN_ERR_HANDLER_INVALID);
        entry.Apex_Class_Name__c = 'HR_MissingClass';
        rejected(entry.Event_Key__c, false, System.Label.HR_GEN_ERR_HANDLER_NOT_FOUND);
        entry.Apex_Class_Name__c = HR_RuntimeDispatcher_Test.class.getName();
        rejected(entry.Event_Key__c, true, System.Label.HR_GEN_ERR_HANDLER_INVALID);
        entry.Execution_Order__c = null;
        rejected(entry.Event_Key__c, false, System.Label.HR_GEN_ERR_CONFIG);
        rejected(null, false, System.Label.HR_GEN_ERR_CONFIG);
    }

    private static void rejected(String eventKey, Boolean triggerOnly, String expected) {
        try {
            if (triggerOnly) {
                HR_RuntimeDispatcher.dispatchTrigger(eventKey, new Map<String,Object>());
            } else {
                HR_RuntimeDispatcher.dispatch(eventKey, new Map<String,Object>());
            }
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(expected, failure.getMessage());
        }
    }
}