@isTest
private with sharing class HR_ConfigService_Test {
    @isTest static void readsActiveMetadataWithoutQueries() {
        Integer beforeCount = Limits.getQueries();
        Assert.areEqual(HR_System_Config__mdt.getInstance('DefaultQueryLimit').Numeric_Value__c.intValue(), HR_ConfigService.getDefaultQueryLimit());
        Assert.areEqual(HR_System_Config__mdt.getInstance('AuditTarget').Config_Value__c, HR_ConfigService.getText('AuditTarget'));
        Assert.areEqual(beforeCount, Limits.getQueries());
    }

    @isTest static void rejectsMissingOrWrongValueKind() {
        for (String key : new List<String>{null, 'MissingConfig', 'DefaultQueryLimit'}) {
            try {
                HR_ConfigService.getText(key);
                Assert.fail();
            } catch (HR_Exception failure) {
                Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG, failure.getMessage());
            }
        }
    }

    @isTest static void rejectsInvalidLimits() {
        for (Decimal value : new List<Decimal>{null, 0, -1, 1.5, Limits.getLimitQueryRows() + 1}) {
            try {
                HR_ConfigService.queryLimit(value);
                Assert.fail();
            } catch (HR_Exception failure) {
                Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG, failure.getMessage());
            }
        }
    }
}