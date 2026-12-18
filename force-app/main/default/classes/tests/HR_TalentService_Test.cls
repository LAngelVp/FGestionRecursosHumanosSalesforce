@isTest
private with sharing class HR_TalentService_Test {
    private class Scenario {
        User actor;
        Id selfId;
        Id reportId;
        Id hiddenEmployee;
        Id course;
        Id hiddenCourse;
    }

    private static Scenario prepare(String persona) {
        Scenario scenario = new Scenario();
        scenario.actor = HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(scenario.actor, persona);
        Id installer = UserInfo.getUserId();
        System.runAs(new User(Id = installer)) {
            List<HR_Employee__c> staff = HR_TestDataFactory.employees(3);
            staff[0].OwnerId = scenario.actor.Id; staff[0].HR_User__c = scenario.actor.Id;
            HR_TestDataFactory.persist(staff);
            scenario.selfId = staff[0].Id; scenario.reportId = staff[1].Id; scenario.hiddenEmployee = staff[2].Id;
            if (persona == 'HR_Admin_PS' || persona == 'HR_Gerente_PS') {
                HR_TestDataFactory.shareEmployee(scenario.reportId, scenario.actor.Id);
            }
            scenario.course = HR_TestDataFactory.course(persona == 'HR_Nomina_PS' ? installer : scenario.actor.Id, 'Curso de prueba').Id;
            scenario.hiddenCourse = HR_TestDataFactory.course(installer, 'Curso privado').Id;
        }
        return scenario;
    }

    private static void verifyEnrollment(Scenario scenario) {
        List<SObject> catalog = HR_TalentService.courses();
        Assert.areEqual(new Set<Id>{scenario.course}, new Map<Id,SObject>(catalog).keySet());
        Assert.isTrue(HR_TalentService.myEnrollments().isEmpty());
        Id enrollment = HR_TalentService.enroll(scenario.course);
        for (Id denied : new List<Id>{scenario.course, scenario.hiddenCourse}) {
            try { HR_TalentService.enroll(denied); Assert.fail(); }
            catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_CAP_ERR_ENROLL, failure.getMessage()); }
        }
        List<SObject> mine = HR_TalentService.myEnrollments();
        Assert.areEqual(1, mine.size()); Assert.isFalse(mine.isEmpty());
        Assert.areEqual(enrollment, mine[0].Id);
        Assert.areEqual(scenario.course, mine[0].get(HR_Course_Enrollment__c.HR_Training_Course__c));
        Assert.areEqual(HR_ConfigService.getText('TrainingEnrolled'), mine[0].get(HR_Course_Enrollment__c.HR_Status__c));
        List<SObject> stored = HR_TestDataFactory.byIds(HR_Course_Enrollment__c.SObjectType, new Set<Id>{enrollment},
            new List<Schema.SObjectField>{HR_Course_Enrollment__c.HR_Employee__c});
        Assert.isFalse(stored.isEmpty()); Assert.areEqual(scenario.selfId, stored[0].get(HR_Course_Enrollment__c.HR_Employee__c));
    }

    private static void cannotReview(Id employee, Decimal score, List<String> goals) {
        try { HR_TalentService.review(employee, 'Ciclo de prueba', '90', score, goals); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_DES_ERR_REVIEW, failure.getMessage()); }
    }

    private static void asReviewer(String persona, String perspective) {
        Scenario scenario = prepare(persona);
        System.runAs(scenario.actor) {
            Assert.isTrue(FeatureManagement.checkPermission('HR_Review_Performance'));
            Decimal score = HR_System_Config__mdt.getInstance('MaxScore').Numeric_Value__c;
            List<String> goals = new List<String>{'Plan de desarrollo', 'Seguimiento'};
            Id review = HR_TalentService.review(scenario.reportId, 'Ciclo de prueba', perspective, score, goals);
            List<SObject> stored = HR_TestDataFactory.byIds(HR_Performance_Review__c.SObjectType, new Set<Id>{review}, new List<Schema.SObjectField>{
                HR_Performance_Review__c.HR_Employee__c, HR_Performance_Review__c.HR_Reviewer__c, HR_Performance_Review__c.HR_Cycle_Name__c,
                HR_Performance_Review__c.HR_Review_Type__c, HR_Performance_Review__c.HR_Overall_Score__c,
                HR_Performance_Review__c.HR_Status__c, HR_Performance_Review__c.HR_Goals_JSON__c});
            Assert.isFalse(stored.isEmpty()); HR_Performance_Review__c row = (HR_Performance_Review__c) stored[0];
            Assert.areEqual(scenario.reportId, row.HR_Employee__c); Assert.areEqual(scenario.actor.Id, row.HR_Reviewer__c);
            Assert.areEqual(perspective, row.HR_Review_Type__c); Assert.areEqual(score, row.HR_Overall_Score__c);
            Assert.areEqual('Ciclo de prueba', row.HR_Cycle_Name__c); Assert.areEqual(HR_ConfigService.getText('ReviewComplete'), row.HR_Status__c);
            Assert.areEqual(goals, (List<String>) JSON.deserialize(row.HR_Goals_JSON__c, List<String>.class));
            cannotReview(scenario.hiddenEmployee, score, goals);
            cannotReview(scenario.reportId, score + 1, goals);
            cannotReview(scenario.reportId, score, new List<String>{''});
            verifyEnrollment(scenario);
        }
    }

    @isTest static void adminReviewsAndEnrollsWithinSharing() { asReviewer('HR_Admin_PS', '360'); }
    @isTest static void managerReviewsSharedStaffAndEnrollsForSelf() { asReviewer('HR_Gerente_PS', '180'); }

    @isTest static void employeeEnrollsButCannotReviewOrForgeAnEnrollment() {
        Scenario scenario = prepare('HR_Empleado_PS');
        System.runAs(scenario.actor) {
            Assert.isFalse(FeatureManagement.checkPermission('HR_Review_Performance'));
            cannotReview(scenario.selfId, HR_System_Config__mdt.getInstance('MinScore').Numeric_Value__c, new List<String>{'Objetivo'});
            List<Database.SaveResult> direct = Database.insert(new List<HR_Course_Enrollment__c>{
                new HR_Course_Enrollment__c(HR_Employee__c = scenario.selfId, HR_Training_Course__c = scenario.course)}, false, AccessLevel.USER_MODE);
            Assert.isFalse(direct.isEmpty()); Assert.isFalse(direct[0].isSuccess());
            Assert.areEqual(System.Label.HR_APR_ERR_DECISION, direct[0].getErrors()[0].getMessage());
            verifyEnrollment(scenario);
        }
    }

    @isTest static void payrollHasNoTalentAccessEvenWithAValidEmployeeIdentity() {
        Scenario scenario = prepare('HR_Nomina_PS');
        System.runAs(scenario.actor) {
            Assert.areEqual(scenario.selfId, HR_Operations.identity().Id);
            Assert.isFalse(FeatureManagement.checkPermission('HR_Review_Performance'));
            Assert.isFalse(HR_Training_Course__c.SObjectType.getDescribe().isAccessible());
            Assert.isFalse(HR_Course_Enrollment__c.SObjectType.getDescribe().isAccessible());
            cannotReview(scenario.selfId, HR_System_Config__mdt.getInstance('MinScore').Numeric_Value__c, new List<String>{'Objetivo'});
            try { HR_TalentService.courses(); Assert.fail(); }
            catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_OBJECT, failure.getMessage()); }
            try { HR_TalentService.enroll(scenario.course); Assert.fail(); }
            catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_OBJECT, failure.getMessage()); }
            try { HR_TalentService.myEnrollments(); Assert.fail(); }
            catch (HR_Exception failure) { Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_OBJECT, failure.getMessage()); }
        }
    }
}