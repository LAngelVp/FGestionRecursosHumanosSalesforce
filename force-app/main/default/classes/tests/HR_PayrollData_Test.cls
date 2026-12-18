@isTest
private with sharing class HR_PayrollData_Test {
    @isTest static void rejectsIncompleteWindowAndUnauthorizedUsers() {
        try { HR_PayrollData.window('CurrentUserById',new Map<String,Object>{'userId'=>UserInfo.getUserId()}); Assert.fail(); }
        catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage()); }
        try { HR_PayrollData.amount('NotConfigured'); Assert.fail(); } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage()); }
        System.runAs(HR_TestDataFactory.minimumUser()) {
            try { HR_PayrollData.authorize(); Assert.fail(); } catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_NOM_ERR_RUN,failure.getMessage()); }
        }
    }
}