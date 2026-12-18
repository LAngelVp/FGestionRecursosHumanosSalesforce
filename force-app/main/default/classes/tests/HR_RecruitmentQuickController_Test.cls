@isTest private with sharing class HR_RecruitmentQuickController_Test {
    @isTest static void appliesOnceToOpenVacancyWithPrivateFile(){
        HR_Branch__c site=HR_TestDataFactory.branch('TEST-ATS');HR_Department__c unit=HR_TestDataFactory.department('Unidad');HR_TestDataFactory.persist(new List<SObject>{unit});
        HR_Position__c job=HR_TestDataFactory.position(unit.Id);HR_TestDataFactory.persist(new List<SObject>{job});
        HR_Job_Requisition__c vacancy=new HR_Job_Requisition__c(Name='Vacante',HR_Openings__c=1,HR_Branch__c=site.Id,HR_Department__c=unit.Id,HR_Position__c=job.Id,HR_Status__c=HR_ConfigService.getText('VacancyOpen'));
        HR_TestDataFactory.persist(new List<SObject>{vacancy});List<Map<String,Object>> available=HR_RecruitmentQuickController.openings();Assert.areEqual(1,available.size());Assert.isFalse(available.isEmpty());
        Assert.areEqual(site.Name,available[0].get('branch'));Assert.areEqual(job.Name,available[0].get('position'));Assert.areEqual(unit.Name,available[0].get('department'));
        HR_Candidate__c person=new HR_Candidate__c(HR_Full_Name__c='Persona Sintética',HR_Email__c='candidate.quick@example.invalid',HR_LinkedIn_URL__c='https://www.linkedin.com/in/synthetic');String cv=EncodingUtil.base64Encode(Blob.valueOf('%PDF-1.4\nfixture\n%%EOF'));
        Id result=HR_RecruitmentQuickController.applyCandidate(vacancy.Id,person,'CV.pdf',cv);List<SObject> applications=HR_DynamicSelector.executeQuery('HiringApplications',new Map<String,Object>{'ids'=>new Set<Id>{result}});Assert.isFalse(applications.isEmpty());
        HR_Application__c application=(HR_Application__c)applications[0];Assert.areEqual(HR_ConfigService.getText('ApplicationStart'),application.HR_Stage__c);Assert.areEqual(vacancy.Id,application.HR_Job_Requisition__c);
        List<SObject> files=HR_DynamicSelector.executeQuery('CandidateAttachments',new Map<String,Object>{'parentId'=>application.HR_Candidate__c});Assert.areEqual(1,files.size());
        try{HR_RecruitmentQuickController.applyCandidate(vacancy.Id,person,'CV.pdf',cv);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ATS_ERR_APPLY,failure.getMessage());}
        HR_PayrollData.write(new List<SObject>{new HR_Job_Requisition__c(Id=vacancy.Id,HR_Status__c='Cerrada')},false);Assert.isTrue(HR_RecruitmentQuickController.openings().isEmpty());
        try{HR_RecruitmentQuickController.applyCandidate(vacancy.Id,person,'CV.pdf',cv);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ATS_ERR_APPLY,failure.getMessage());}
        Assert.areEqual(1,HR_DynamicSelector.executeQuery('SeedApplications',new Map<String,Object>{'opening'=>vacancy.Id}).size());
    }
}