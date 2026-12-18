public with sharing class HR_OnboardingService {
    private static HR_Exception invalid() { return new HR_Exception(System.Label.HR_ONB_ERR_CONVERT); }
    private static void write(List<SObject> rows,Boolean createRows) {
        List<Database.SaveResult> results=createRows?Database.insert(rows,false,AccessLevel.USER_MODE):Database.update(rows,false,AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) { if (!result.isSuccess()) { throw invalid(); } }
    }
    private static Map<Id,SObject> selected(String plan,Set<Id> ids) {
        List<SObject> rows=HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'ids'=>ids});
        if (rows.size()!=ids.size()) { throw invalid(); } return new Map<Id,SObject>(rows);
    }
    @InvocableMethod
    public static void convert(List<Id> applicationIds) {
        Set<Id> ids=new Set<Id>(applicationIds); if (ids.isEmpty()) { return; }
        List<SObject> locked=HR_DynamicSelector.lockRows('HiringApplications',new Map<String,Object>{'ids'=>ids});
        if (locked.size()!=ids.size()) { throw invalid(); }
        String hired=HR_ConfigService.getText('HiredStage'); Map<Id,HR_Application__c> pending=new Map<Id,HR_Application__c>(); Set<Id> openings=new Set<Id>();
        for (SObject item : locked) {
            HR_Application__c application=(HR_Application__c)item;
            if (application.HR_Converted_Employee__c!=null || application.HR_Stage__c!=hired) { continue; }
            if (application.HR_Candidate__c==null || pending.containsKey(application.HR_Candidate__c)) { throw invalid(); }
            pending.put(application.HR_Candidate__c,application); openings.add(application.HR_Job_Requisition__c);
        }
        if (pending.isEmpty()) { return; }
        Map<Id,SObject> candidates=selected('HiringCandidates',pending.keySet()), requisitions=selected('HiringOpenings',openings);
        String active=HR_ConfigService.getText('ActiveEmployee');
        List<HR_Employee__c> employees=new List<HR_Employee__c>(); Date today=Date.today();
        for (Id candidateId : pending.keySet()) {
            HR_Candidate__c candidate=(HR_Candidate__c)candidates.get(candidateId); HR_Job_Requisition__c opening=(HR_Job_Requisition__c)requisitions.get(pending.get(candidateId).HR_Job_Requisition__c);
            if (String.isBlank(candidate.HR_Full_Name__c) || String.isBlank(candidate.HR_Email__c) || opening.HR_Hiring_Manager__c==null) { throw invalid(); }
            employees.add(new HR_Employee__c(HR_Source_Candidate__c=String.valueOf(candidateId),HR_Legal_Name__c=candidate.HR_Full_Name__c,
                HR_Last_Name__c=candidate.HR_Full_Name__c.left(HR_Employee__c.HR_Last_Name__c.getDescribe().getLength()),HR_Email__c=candidate.HR_Email__c,
                HR_Hire_Date__c=today,HR_Status__c=active,HR_Position__c=opening.HR_Position__c,HR_Department__c=opening.HR_Department__c));
        }
        Savepoint checkpoint=Database.setSavepoint();
        try {
            write(employees,true); List<SObject> tasks=new List<SObject>(); List<HR_Application__c> changes=new List<HR_Application__c>();
            for (HR_Employee__c employee : employees) {
                HR_Application__c application=pending.get((Id)employee.HR_Source_Candidate__c);
                HR_Job_Requisition__c opening=(HR_Job_Requisition__c)requisitions.get(application.HR_Job_Requisition__c);
                tasks.addAll(HR_OffboardingService.tasks(employee.Id,opening.HR_Hiring_Manager__c,false));
                changes.add(new HR_Application__c(Id=application.Id,HR_Converted_Employee__c=employee.Id,HR_Hired_Date__c=today));
            }
            write(tasks,true); write(changes,false);
        } catch (Exception failure) { Database.rollback(checkpoint); throw invalid(); } finally { Database.releaseSavepoint(checkpoint); }
    }
}