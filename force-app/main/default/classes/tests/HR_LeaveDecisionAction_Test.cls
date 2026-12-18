@isTest
private with sharing class HR_LeaveDecisionAction_Test {
    @isTest static void cannotForgeDecisionFromStandaloneInvocation() {
        try { HR_LeaveDecisionAction.record(new List<HR_Leave_Request__c>()); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage()); }
        Assert.areEqual(0,Limits.getDmlRows());
    }
}