@isTest
private with sharing class HR_TalentService_Test {
    @isTest static void managerEditsDraftAndCompletionFreezesIt() {
        Scenario scenario=prepare('HR_Gerente_PS');
        System.runAs(scenario.actor){
            Map<String,String> states=HR_TalentService.workflow();
            HR_Performance_Review__c input=new HR_Performance_Review__c(HR_Employee__c=scenario.reportId,HR_Cycle_Name__c='Ciclo UX',HR_Review_Type__c='180',
                HR_Period_Start__c=Date.today().addMonths(-1),HR_Period_End__c=Date.today(),HR_Strengths__c='Organización',HR_Action_Plan__c='Práctica guiada');
            input.Id=HR_TalentService.saveReview(input,new List<String>{'Primero'},false);
            List<SObject> drafts=HR_TalentService.reviews('UX',states.get('ReviewDraft'));Assert.areEqual(1,drafts.size());Assert.isFalse(drafts.isEmpty());Assert.areEqual(input.Id,drafts[0].Id);
            Assert.isTrue(HR_TalentService.reviews('otro ciclo',null).isEmpty());
            input.HR_Self_Score__c=80;input.HR_Manager_Score__c=90;input.HR_Overall_Score__c=85;input.HR_Areas_Improvement__c='Seguimiento';
            HR_TalentService.saveReview(input,new List<String>{'Segundo'},false);
            Assert.areEqual(new List<String>{'Segundo'},HR_TalentService.reviewGoals(input.Id));
            HR_TalentService.saveReview(input,new List<String>{'Segundo'},true);
            Assert.isTrue(HR_TalentService.reviews('UX',states.get('ReviewDraft')).isEmpty());
            try{HR_TalentService.saveReview(input,new List<String>{'Otro'},false);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_DES_ERR_REVIEW,failure.getMessage());}
            Assert.areEqual(2,HR_DynamicSelector.executeQuery('AuditByAction',new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(input.Id)},'action'=>HR_ConfigService.getText('AuditUpdate')}).size());
        }
    }

    @isTest static void lastSeatIsSharedAcrossPrivateEmployeeRecords() {
        User first=HR_TestDataFactory.minimumUser(),second=HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(first,'HR_Empleado_PS');HR_TestDataFactory.grantPersona(second,'HR_Empleado_PS');
        HR_Training_Course__c course;Id draft;Id enrollment;
        System.runAs(new User(Id=UserInfo.getUserId())){
            List<HR_Employee__c> staff=HR_TestDataFactory.employees(2);staff[0].OwnerId=first.Id;staff[0].HR_User__c=first.Id;staff[1].OwnerId=second.Id;staff[1].HR_User__c=second.Id;HR_TestDataFactory.persist(staff);
            course=HR_TestDataFactory.course(first.Id,'UX compartido');HR_PayrollData.write(new List<SObject>{new HR_Training_Course__c(Id=course.Id,HR_Max_Capacity__c=1)},false);
            HR_TestDataFactory.persist(new List<SObject>{new HR_Training_Course__Share(ParentId=course.Id,UserOrGroupId=second.Id,AccessLevel='Read',RowCause=Schema.HR_Training_Course__Share.RowCause.Manual)});
            HR_Training_Course__c unpublished=new HR_Training_Course__c(Name='UX borrador',OwnerId=first.Id);HR_TestDataFactory.persist(new List<SObject>{unpublished});draft=unpublished.Id;
        }
        System.runAs(first){
            try{HR_TalentService.enroll(draft);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_CAP_ERR_FULL,failure.getMessage());}
            enrollment=HR_TalentService.enroll(course.Id);List<SObject> catalog=HR_TalentService.catalog('compartido');Assert.areEqual(1,catalog.size());Assert.isFalse(catalog.isEmpty());
            Assert.areEqual(1,catalog[0].get(HR_Training_Course__c.HR_Enrollment_Count__c));
            try{HR_TalentService.advance(enrollment,true,90);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_CAP_ERR_PROGRESS,failure.getMessage());}
            HR_TalentService.advance(enrollment,false,null);HR_TalentService.advance(enrollment,true,90);
            List<SObject> mine=HR_TalentService.tracking();Assert.isFalse(mine.isEmpty());Assert.areEqual(HR_ConfigService.getText('EnrollmentDone'),mine[0].get(HR_Course_Enrollment__c.HR_Status__c));
            Assert.areEqual(Date.today(),mine[0].get(HR_Course_Enrollment__c.HR_Completion_Date__c));Assert.areEqual(90,mine[0].get(HR_Course_Enrollment__c.HR_Score__c));
            List<Map<String,Object>> learning=HR_TalentService.myLearning();Assert.isFalse(learning.isEmpty());Assert.areEqual(course.Name,learning[0].get('courseName'));
        }
        System.runAs(second){Assert.isTrue(HR_TalentService.tracking().isEmpty());Assert.isTrue(HR_TalentService.myLearning().isEmpty());
            try{HR_TalentService.enroll(course.Id);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_CAP_ERR_FULL,failure.getMessage());}
            try{HR_TalentService.advance(enrollment,false,null);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_CAP_ERR_PROGRESS,failure.getMessage());}
        }
    }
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
    @isTest static void administrationGradesTheSelectedCourseOnly(){Scenario scenario=prepare('HR_Admin_PS');System.runAs(scenario.actor){Id entry=HR_TalentService.enroll(scenario.course);List<Map<String,Object>> roster=HR_TalentService.roster(scenario.course);Assert.areEqual(1,roster.size());Assert.areEqual(entry,roster[0].get('id'));try{HR_TalentService.grade(scenario.hiddenCourse,entry,80);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_CAP_ERR_PROGRESS,failure.getMessage());}HR_TalentService.grade(scenario.course,entry,88);roster=HR_TalentService.roster(scenario.course);Assert.areEqual(88,roster[0].get('score'));Assert.areEqual(HR_ConfigService.getText('EnrollmentDone'),roster[0].get('status'));}}
    @isTest static void managerReviewsSharedStaffAndEnrollsForSelf() { asReviewer('HR_Gerente_PS', '180'); }

    @isTest static void employeeEnrollsButCannotReviewOrForgeAnEnrollment() {
        Scenario scenario = prepare('HR_Empleado_PS');
        System.runAs(scenario.actor) {
            Assert.isFalse(FeatureManagement.checkPermission('HR_Review_Performance'));
            try{HR_TalentService.roster(scenario.course);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_POLICY,failure.getMessage());}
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