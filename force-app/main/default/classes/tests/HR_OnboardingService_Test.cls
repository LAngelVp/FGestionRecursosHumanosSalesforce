@isTest
private with sharing class HR_OnboardingService_Test {
    private static List<HR_Application__c> hireChanges(List<HR_Application__c> applications) {
        String hired = HR_ConfigService.getText('HiredStage');
        List<HR_Application__c> changes = new List<HR_Application__c>();
        for (HR_Application__c application : applications) {
            changes.add(new HR_Application__c(Id = application.Id, HR_Stage__c = hired));
        }
        return changes;
    }

    private static Map<String,Object> candidateKeys(List<HR_Application__c> applications) {
        Set<String> keys = new Set<String>();
        for (HR_Application__c application : applications) { keys.add(String.valueOf(application.HR_Candidate__c)); }
        return new Map<String,Object>{'keys' => keys};
    }


    @isTest static void hiresTwoHundredThroughFlowAndReplayDoesNotWrite() {
        List<HR_Application__c> applications = HR_TestDataFactory.applications(HR_TestDataFactory.BULK_SIZE, UserInfo.getUserId());
        Set<Id> ids = new Map<Id,HR_Application__c>(applications).keySet();
        Map<String,Object> applicationFilter = new Map<String,Object>{'ids' => ids};
        List<SObject> beforeHire = HR_DynamicSelector.executeQuery('ApplicationAnalytics', applicationFilter);
        Assert.areEqual(ids.size(), beforeHire.size());
        for (SObject row : beforeHire) { Assert.isNull(row.get(HR_Application__c.HR_Time_To_Hire__c)); }
        Date opened = Date.today().addDays(-7);
        Test.setCreatedDate(applications[0].HR_Job_Requisition__c, Datetime.newInstance(opened, Time.newInstance(12,0,0,0)));
        Test.startTest();
        List<Database.SaveResult> changes = Database.update(hireChanges(applications), false, AccessLevel.USER_MODE);
        for (Database.SaveResult change : changes) { Assert.isTrue(change.isSuccess(), JSON.serialize(change.getErrors())); }
        Integer writes = Limits.getDmlStatements();
        HR_OnboardingService.convert(new List<Id>(ids));
        Assert.areEqual(writes, Limits.getDmlStatements());
        Test.stopTest();

        List<SObject> employees = HR_DynamicSelector.executeQuery('HiringEmployees', candidateKeys(applications));
        Assert.areEqual(HR_TestDataFactory.BULK_SIZE, employees.size());
        Map<String,Id> hiredByCandidate = new Map<String,Id>();
        for (SObject row : employees) { hiredByCandidate.put(((HR_Employee__c) row).HR_Source_Candidate__c, row.Id); }
        List<SObject> converted = HR_DynamicSelector.executeQuery('HiringApplications', applicationFilter);
        Assert.areEqual(ids.size(), converted.size());
        for (SObject row : converted) {
            HR_Application__c application = (HR_Application__c) row;
            Assert.isNotNull(application.HR_Converted_Employee__c);
            Assert.areEqual(hiredByCandidate.get(String.valueOf(application.HR_Candidate__c)), application.HR_Converted_Employee__c);
        }
        List<SObject> durations = HR_DynamicSelector.executeQuery('ApplicationAnalytics', applicationFilter);
        Assert.areEqual(ids.size(), durations.size());
        for (SObject row : durations) { Assert.areEqual(7, row.get(HR_Application__c.HR_Time_To_Hire__c)); }

        Set<Id> employeeIds = new Set<Id>(hiredByCandidate.values());
        List<SObject> assignments = HR_DynamicSelector.executeQuery('F8LifeTasks', new Map<String,Object>{'ids' => employeeIds,'phase'=>HR_OffboardingService.rule('in')});
        Map<String,String> expected=new Map<String,String>{HR_OffboardingService.rule('it')=>System.Label.HR_ONB_LBL_TASK_IT,HR_OffboardingService.rule('hr')=>System.Label.HR_ONB_LBL_TASK_PEOPLE,HR_OffboardingService.rule('lead')=>System.Label.HR_ONB_LBL_TASK_MANAGER};
        Assert.areEqual(HR_TestDataFactory.BULK_SIZE * expected.size(), assignments.size());
        Map<Id,Set<String>> areasByEmployee = new Map<Id,Set<String>>();
        for (SObject row : assignments) {
            HR_Lifecycle_Task__c item=(HR_Lifecycle_Task__c)row;Assert.areEqual(expected.get(item.HR_Area__c),item.Name);if(item.HR_Area__c==HR_OffboardingService.rule('lead')){Assert.areEqual(UserInfo.getUserId(),item.HR_Assigned_User__c);}
            if(!areasByEmployee.containsKey(item.HR_Employee__c)){areasByEmployee.put(item.HR_Employee__c,new Set<String>());}Assert.isTrue(areasByEmployee.get(item.HR_Employee__c).add(item.HR_Area__c));
        }
        Assert.areEqual(employeeIds,areasByEmployee.keySet());for(Set<String> areas:areasByEmployee.values()){Assert.areEqual(expected.keySet(),areas);}
    }

    @isTest static void rejectsMissingManagerAndSkipsUnhiredApplications() {
        List<HR_Application__c> applications = HR_TestDataFactory.applications(1, null);
        HR_OnboardingService.convert(new List<Id>{applications[0].Id});
        List<Database.SaveResult> results = Database.update(hireChanges(applications), false, AccessLevel.USER_MODE);
        Assert.isFalse(results.isEmpty()); Assert.isFalse(results[0].isSuccess());
        Assert.isTrue(results[0].getErrors()[0].getMessage().contains(System.Label.HR_ONB_ERR_CONVERT));
        Assert.isTrue(HR_DynamicSelector.executeQuery('HiringEmployees', candidateKeys(applications)).isEmpty());
        List<SObject> saved = HR_DynamicSelector.executeQuery('HiringApplications', new Map<String,Object>{'ids' => new Set<Id>{applications[0].Id}});
        Assert.isFalse(saved.isEmpty()); Assert.isNull(((HR_Application__c) saved[0]).HR_Converted_Employee__c);
    }

    @isTest static void rollsBackValidSiblingWhenAnEmployeeCannotBeInserted() {
        List<HR_Application__c> applications = HR_TestDataFactory.applications(2, UserInfo.getUserId());
        List<SObject> candidates = HR_DynamicSelector.executeQuery('HiringCandidates', new Map<String,Object>{'ids' => new Set<Id>{applications[1].HR_Candidate__c}});
        Assert.isFalse(candidates.isEmpty());
        List<HR_Employee__c> existing = HR_TestDataFactory.employees(1);
        existing[0].HR_Email__c = ((HR_Candidate__c) candidates[0]).HR_Email__c;
        HR_TestDataFactory.persist(existing);
        String hired = HR_ConfigService.getText('HiredStage');
        try { Database.update(hireChanges(applications), true, AccessLevel.USER_MODE); Assert.fail(); }
        catch (DmlException failure) { Assert.isTrue(failure.getDmlMessage(0).contains(System.Label.HR_ONB_ERR_CONVERT)); }
        Assert.isTrue(HR_DynamicSelector.executeQuery('HiringEmployees', candidateKeys(applications)).isEmpty());
        List<SObject> stored = HR_DynamicSelector.executeQuery('HiringApplications', new Map<String,Object>{'ids' => new Map<Id,HR_Application__c>(applications).keySet()});
        Assert.areEqual(applications.size(), stored.size());
        for (SObject row : stored) { Assert.areNotEqual(hired, ((HR_Application__c) row).HR_Stage__c); }
    }
}