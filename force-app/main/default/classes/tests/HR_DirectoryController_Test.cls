@isTest
private with sharing class HR_DirectoryController_Test {
    @isTest static void filtersByPrefixAndDepartmentWithoutPrivateColumns() {
        HR_Department__c department = HR_TestDataFactory.department('Unidad');
        HR_TestDataFactory.persist(new List<SObject>{department});
        List<HR_Employee__c> rows = HR_TestDataFactory.employees(2);
        rows[0].HR_Department__c = department.Id;
        HR_TestDataFactory.persist(rows);
        Assert.areEqual(2, HR_DirectoryController.search(null, null).size());
        List<SObject> selected = HR_DirectoryController.search('  Synthetic  ', department.Id);
        Assert.isFalse(selected.isEmpty()); Assert.areEqual(1, selected.size()); Assert.areEqual(rows[0].Id, selected[0].Id);
        Assert.isFalse(selected[0].getPopulatedFieldsAsMap().containsKey(HR_Employee__c.HR_Current_Salary__c.getDescribe().getName()));
        Assert.isTrue(HR_DirectoryController.search('%', null).isEmpty());
        Assert.areEqual(2, HR_DirectoryController.chart().size());
    }

    @isTest static void employeeSeesOnlyOwnedRowsWithLimitedFls() {
        User actor = HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(actor, 'HR_Empleado_PS');
        User installer = new User(Id = UserInfo.getUserId());
        List<HR_Employee__c> rows = HR_TestDataFactory.employees(2);
        System.runAs(installer) {
            rows[0].OwnerId = actor.Id;
            HR_TestDataFactory.persist(rows);
        }
        System.runAs(actor) {
            Assert.isFalse(HR_Employee__c.HR_Current_Salary__c.getDescribe().isAccessible());
            List<SObject> visible = HR_DirectoryController.search(null, null);
            Assert.areEqual(1, visible.size()); Assert.isFalse(visible.isEmpty()); Assert.areEqual(rows[0].Id, visible[0].Id);
            Assert.areEqual(1, HR_DirectoryController.chart().size());
        }
    }

    @isTest static void deniesDirectoryWithoutTheFunctionalPermission() {
        User actor = HR_TestDataFactory.minimumUser();
        System.runAs(actor) {
            Assert.isFalse(HR_Employee__c.SObjectType.getDescribe().isAccessible());
            try {
                HR_DirectoryController.chart();
                Assert.fail();
            } catch (AuraHandledException denied) {
                Assert.isNotNull(denied.getMessage());
            }
        }
    }
}