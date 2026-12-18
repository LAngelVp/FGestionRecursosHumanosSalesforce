public with sharing class HR_RecruitmentQuickController {
    private static Map<Id,SObject> names(String plan,Set<Id> ids){ids.remove(null);return ids.isEmpty()?new Map<Id,SObject>():new Map<Id,SObject>(HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'ids'=>ids}));}
    private static String nameOf(Map<Id,SObject> values,Id key){return values.containsKey(key)?(String)values.get(key).get('Name'):null;}
    @AuraEnabled(cacheable=true) public static List<Map<String,Object>> openings(){HR_EmployeeFiles.authorize();List<SObject> rows=HR_DynamicSelector.executeQuery('OpenVacancies',new Map<String,Object>{'stage'=>HR_ConfigService.getText('VacancyOpen')});
        Set<Id> jobs=new Set<Id>(),units=new Set<Id>(),sites=new Set<Id>();for(SObject row:rows){HR_Job_Requisition__c v=(HR_Job_Requisition__c)row;jobs.add(v.HR_Position__c);units.add(v.HR_Department__c);sites.add(v.HR_Branch__c);}
        Map<Id,SObject> titles=names('EnterprisePositions',jobs),departments=names('EnterpriseDepartments',units),branches=names('BranchNames',sites);List<Map<String,Object>> result=new List<Map<String,Object>>();
        for(SObject row:rows){HR_Job_Requisition__c v=(HR_Job_Requisition__c)row;result.add(new Map<String,Object>{'id'=>v.Id,'name'=>v.Name,'position'=>nameOf(titles,v.HR_Position__c),'department'=>nameOf(departments,v.HR_Department__c),'branch'=>nameOf(branches,v.HR_Branch__c)});}return result;
    }
    @AuraEnabled public static Id applyCandidate(Id vacancyId,HR_Candidate__c candidate,String name,String data){HR_EmployeeFiles.authorize();
        if(candidate==null || candidate.Id!=null || String.isBlank(candidate.HR_Full_Name__c) || String.isBlank(candidate.HR_Email__c)){throw HR_Operations.problem(System.Label.HR_ATS_ERR_APPLY);}
        Blob file=HR_EmployeeFiles.validated(name,data,false,true);List<SObject> openings=HR_DynamicSelector.lockRows('QuickVacancy',new Map<String,Object>{'recordId'=>vacancyId});
        if(openings.isEmpty() || ((HR_Job_Requisition__c)openings[0]).HR_Status__c!=HR_ConfigService.getText('VacancyOpen') || ((HR_Job_Requisition__c)openings[0]).HR_Openings__c<=0){throw HR_Operations.problem(System.Label.HR_ATS_ERR_APPLY);}
        HR_Candidate__c person=new HR_Candidate__c(HR_Full_Name__c=candidate.HR_Full_Name__c.trim(),HR_Email__c=candidate.HR_Email__c.trim(),HR_Phone__c=candidate.HR_Phone__c,HR_LinkedIn_URL__c=candidate.HR_LinkedIn_URL__c,
            HR_Current_Title__c=candidate.HR_Current_Title__c,HR_Years_Experience__c=candidate.HR_Years_Experience__c,HR_Expected_Salary__c=candidate.HR_Expected_Salary__c,HR_Location__c=candidate.HR_Location__c,HR_Notes__c=candidate.HR_Notes__c,HR_Source__c=candidate.HR_Source__c);
        if(String.isNotBlank(person.HR_LinkedIn_URL__c) && !Pattern.matches('(?i)^https://([a-z0-9-]+\\.)?linkedin\\.com/in/[a-z0-9%_/-]+/?$',person.HR_LinkedIn_URL__c)){throw HR_Operations.problem(System.Label.HR_ATS_ERR_APPLY);}
        Savepoint checkpoint=Database.setSavepoint();try{HR_PayrollData.write(new List<SObject>{person},true);
            HR_Application__c submission=new HR_Application__c(HR_Job_Requisition__c=vacancyId,HR_Candidate__c=person.Id,HR_Stage__c=HR_ConfigService.getText('ApplicationStart'));HR_PayrollData.write(new List<SObject>{submission},true);
            HR_PayrollData.write(new List<SObject>{new ContentVersion(Title=name,PathOnClient=name,VersionData=file,FirstPublishLocationId=person.Id,SharingPrivacy='P')},true);HR_PayrollData.evidence(submission,'AuditCreate');return submission.Id;
        }catch(Exception failure){Database.rollback(checkpoint);throw HR_Operations.problem(System.Label.HR_ATS_ERR_APPLY);}finally{Database.releaseSavepoint(checkpoint);}
    }
}