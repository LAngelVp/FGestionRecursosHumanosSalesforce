@isTest
private with sharing class HR_PayrollTransport_Test {
    @isTest static void rejectsMismatchedTransportContract() {
        try { new HR_PayrollTransport().execute(new Map<String,Object>()); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage()); }
    }
}