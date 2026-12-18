@isTest
private with sharing class HR_IntegrationService_Test {
    @isTest static void refusesDisabledAndMalformedProviderConfiguration() {
        String key=HR_PayrollData.text('StampProvider');
        try { HR_IntegrationService.provider(key); Assert.fail(); } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_INT_ERR_PROVIDER,failure.getMessage()); }
        HR_IntegrationService.fixture=HR_TestDataFactory.activeProvider('StampProvider'); HR_IntegrationService.fixture.Endpoint_Path__c='';
        try { HR_IntegrationService.provider(key); Assert.fail(); } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_INT_ERR_PROVIDER,failure.getMessage()); }
        try { HR_IntegrationService.reference(''); Assert.fail(); } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_INT_ERR_PROVIDER,failure.getMessage()); }
    }
}