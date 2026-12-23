@isTest
private with sharing class HR_DirectoryController_Test {
    @isTest static void pagesTwoHundredWithoutDuplicatesAndBoundsQueries(){
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(HR_TestDataFactory.BULK_SIZE);HR_TestDataFactory.persist(staff);
        Set<Id> ids=new Set<Id>();Id cursor;Test.startTest();Integer before=Limits.getQueries();
        do{Map<String,Object> result=HR_DirectoryController.page(null,null,null,null,false,null,cursor);List<Map<String,Object>> rows=(List<Map<String,Object>>)result.get('rows');
            Assert.isTrue(rows.size()<HR_Query_Config__mdt.getInstance('DirectoryPage').Query_Limit__c);for(Map<String,Object> row:rows){Assert.isTrue(ids.add((Id)row.get('Id')));}cursor=(Id)result.get('afterId');}while(cursor!=null);
        Assert.areEqual(staff.size(),ids.size());Assert.isTrue(Limits.getQueries()-before<=8);Assert.isTrue(((List<Map<String,Object>>)HR_DirectoryController.page(null,null,null,null,true,staff[0].Id,null).get('rows')).isEmpty());Test.stopTest();
    }
    @isTest static void combinesFourSearchFieldsWithDepartmentPositionAndStage() {
        HR_Department__c unit=HR_TestDataFactory.department('Centro de prueba');HR_TestDataFactory.persist(new List<SObject>{unit});
        HR_Position__c job=HR_TestDataFactory.position(unit.Id);HR_TestDataFactory.persist(new List<SObject>{job});
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(3);String stage=HR_ConfigService.getText('ActiveEmployee');
        staff[0].HR_First_Name__c='Emma';staff[0].HR_Last_Name__c='Pradera';staff[0].HR_Email__c='laboral@example.invalid';staff[0].HR_Employee_Code__c='UX5';
        staff[0].HR_Department__c=unit.Id;staff[0].HR_Position__c=job.Id;staff[0].HR_Status__c=stage;HR_TestDataFactory.persist(staff);
        HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=staff[1].Id,HR_Manager__c=staff[0].Id)},false);
        for(String match:new List<String>{'EMM','adera','laboral@','UX5'}){
            List<Map<String,Object>> found=HR_DirectoryController.directory(match,unit.Id,job.Id,stage,true);Assert.areEqual(1,found.size());Assert.isFalse(found.isEmpty());
            Assert.areEqual(staff[0].Id,found[0].get('Id'));Assert.areEqual(unit.Name,found[0].get('department'));Assert.areEqual(job.Name,found[0].get('position'));Assert.areEqual(1,found[0].get('reports'));
        }
        Assert.areEqual(3,HR_DirectoryController.directory(null,null,null,null,true).size());Assert.isTrue(HR_DirectoryController.directory('%',unit.Id,job.Id,stage,false).isEmpty());
        Map<String,Object> choices=HR_DirectoryController.filters();Assert.areEqual(1,((List<SObject>)choices.get('units')).size());Assert.areEqual(false,choices.get('moreJobs'));
    }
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