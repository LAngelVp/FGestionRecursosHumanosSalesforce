@isTest
private with sharing class HR_Exception_Test {
    @isTest static void preservesDomainMessage() {
        try {
            throw HR_Exception.invalidConfig();
        } catch (HR_Exception failure) {
            Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG, failure.getMessage());
        }
    }
}