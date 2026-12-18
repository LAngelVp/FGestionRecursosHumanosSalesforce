public with sharing class HR_TalentService {
    @AuraEnabled(cacheable=true) public static List<SObject> courses() { return HR_DynamicSelector.executeQuery('TrainingCourses',null); }
    @AuraEnabled(cacheable=true) public static List<SObject> myEnrollments() {
        return HR_DynamicSelector.executeQuery('MyEnrollments',new Map<String,Object>{'employeeId'=>HR_Operations.identity().Id});
    }
    @AuraEnabled public static Id enroll(Id courseId) {
        List<SObject> matches=HR_DynamicSelector.executeQuery('CourseById',new Map<String,Object>{'courseId'=>courseId});
        if (matches.isEmpty()) { throw HR_Operations.problem(System.Label.HR_CAP_ERR_ENROLL); }
        Id employeeId=HR_Operations.identity().Id;
        HR_Course_Enrollment__c row=new HR_Course_Enrollment__c(HR_Employee__c=employeeId,HR_Training_Course__c=courseId,
            HR_Key__c=HR_Operations.key(employeeId,courseId),HR_Status__c=HR_ConfigService.getText('TrainingEnrolled'));
        HR_Operations.save(row,System.Label.HR_CAP_ERR_ENROLL); return row.Id;
    }
    @AuraEnabled public static Id review(Id employeeId,String cycle,String reviewType,Decimal score,List<String> goals) {
        HR_System_Config__mdt low=HR_System_Config__mdt.getInstance('MinScore'), high=HR_System_Config__mdt.getInstance('MaxScore');
        if (low==null || high==null || !low.Is_Active__c || !high.Is_Active__c || low.Numeric_Value__c==null || high.Numeric_Value__c==null) { throw HR_Exception.invalidConfig(); }
        if (!FeatureManagement.checkPermission('HR_Review_Performance') || String.isBlank(cycle) || String.isBlank(reviewType) || goals==null || goals.isEmpty() ||
            score==null || score<low.Numeric_Value__c || score>high.Numeric_Value__c) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        for (String goal : goals) { if (String.isBlank(goal)) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); } }
        String serialized=JSON.serialize(goals);
        if (serialized.length()>HR_Performance_Review__c.HR_Goals_JSON__c.getDescribe().getLength() ||
            HR_DynamicSelector.executeQuery('EmployeeById',new Map<String,Object>{'employeeId'=>employeeId}).isEmpty()) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        HR_Performance_Review__c entry=new HR_Performance_Review__c(HR_Employee__c=employeeId,HR_Reviewer__c=UserInfo.getUserId(),HR_Cycle_Name__c=cycle,
            HR_Review_Type__c=reviewType,HR_Overall_Score__c=score,HR_Goals_JSON__c=serialized,HR_Status__c=HR_ConfigService.getText('ReviewComplete'));
        HR_Operations.save(entry,System.Label.HR_DES_ERR_REVIEW); return entry.Id;
    }
}