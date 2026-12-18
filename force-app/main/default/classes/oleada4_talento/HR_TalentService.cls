public with sharing class HR_TalentService {
    @AuraEnabled(cacheable=true) public static List<SObject> courses() { return HR_DynamicSelector.executeQuery('TrainingCourses',null); }
    @AuraEnabled(cacheable=true) public static List<SObject> myEnrollments() {
        return HR_DynamicSelector.executeQuery('MyEnrollments',new Map<String,Object>{'employeeId'=>HR_Operations.identity().Id});
    }
    @AuraEnabled public static Id enroll(Id courseId) {
        List<SObject> matches=HR_DynamicSelector.lockRows('EnterpriseSeat',new Map<String,Object>{'courseId'=>courseId});
        if (matches.isEmpty()) { throw HR_Operations.problem(System.Label.HR_CAP_ERR_ENROLL); }
        HR_Training_Course__c course=(HR_Training_Course__c)matches[0];
        if (!new Set<String>{HR_ConfigService.getText('CoursePublished'),HR_ConfigService.getText('CourseRunning')}.contains(course.HR_Status__c) ||
            (course.HR_Max_Capacity__c!=null && course.HR_Enrollment_Count__c!=null && course.HR_Enrollment_Count__c>=course.HR_Max_Capacity__c)) { throw HR_Operations.problem(System.Label.HR_CAP_ERR_FULL); }
        Id employeeId=HR_Operations.identity().Id;
        HR_Course_Enrollment__c row=new HR_Course_Enrollment__c(HR_Employee__c=employeeId,HR_Training_Course__c=courseId,
            HR_Key__c=HR_Operations.key(employeeId,courseId),HR_Status__c=HR_ConfigService.getText('TrainingEnrolled'));
        HR_Operations.save(row,System.Label.HR_CAP_ERR_ENROLL); return row.Id;
    }
    @AuraEnabled public static Id review(Id employeeId,String cycle,String reviewType,Decimal score,List<String> goals) {
        return saveReview(new HR_Performance_Review__c(HR_Employee__c=employeeId,HR_Cycle_Name__c=cycle,HR_Review_Type__c=reviewType,HR_Overall_Score__c=score),goals,true);
    }
    @AuraEnabled(cacheable=true) public static List<SObject> catalog(String text) {
        return HR_DynamicSelector.executeQuery(FeatureManagement.checkPermission('HR_Manage_Enterprise')?'EnterpriseCourses':'F8PublishedCourses',new Map<String,Object>{'needle'=>pattern(text),'stages'=>new Set<String>{HR_ConfigService.getText('CoursePublished'),HR_ConfigService.getText('CourseRunning')}});
    }
    @AuraEnabled(cacheable=true) public static List<Map<String,Object>> roster(Id courseId){HR_PolicyService.authorize();List<SObject> rows=HR_PayrollData.window('F8CourseMembers',new Map<String,Object>{'courseId'=>courseId});Set<Id> ids=new Set<Id>();for(SObject row:rows){ids.add(((HR_Course_Enrollment__c)row).HR_Employee__c);}Map<Id,SObject> staff=new Map<Id,SObject>(HR_DynamicSelector.executeQuery('F8CoursePeople',new Map<String,Object>{'ids'=>ids}));List<Map<String,Object>> output=new List<Map<String,Object>>();for(SObject row:rows){HR_Course_Enrollment__c entry=(HR_Course_Enrollment__c)row;HR_Employee__c employee=(HR_Employee__c)staff.get(entry.HR_Employee__c);if(employee!=null){output.add(new Map<String,Object>{'id'=>entry.Id,'name'=>employee.HR_First_Name__c+' '+employee.HR_Last_Name__c,'status'=>entry.HR_Status__c,'score'=>entry.HR_Score__c});}}return output;}
    @AuraEnabled public static void grade(Id courseId,Id enrollmentId,Decimal score){HR_PolicyService.authorize();if(!validScore(score)){throw HR_Operations.problem(System.Label.HR_CAP_ERR_PROGRESS);}List<SObject> entries=HR_DynamicSelector.lockRows('F8Grade',new Map<String,Object>{'entry'=>enrollmentId,'courseId'=>courseId});if(entries.isEmpty()){throw HR_Operations.problem(System.Label.HR_CAP_ERR_PROGRESS);}HR_Operations.save(new HR_Course_Enrollment__c(Id=entries[0].Id,HR_Score__c=score,HR_Completion_Date__c=Date.today(),HR_Status__c=HR_ConfigService.getText('EnrollmentDone')),System.Label.HR_CAP_ERR_PROGRESS);HR_PayrollData.evidence(entries[0],'AuditUpdate');}
    @AuraEnabled(cacheable=true) public static List<SObject> reviews(String cycle,String status) {
        return HR_DynamicSelector.executeQuery('EnterpriseReviews',new Map<String,Object>{'needle'=>pattern(cycle),'stage'=>String.isBlank(status)?null:status});
    }
    private static String pattern(String value) { return String.isBlank(value)?null:'%'+value.trim().replace('\\','\\\\').replace('%','\\%').replace('_','\\_')+'%'; }
    @AuraEnabled(cacheable=true) public static List<String> reviewGoals(Id recordId) {
        List<SObject> rows=HR_DynamicSelector.executeQuery('EnterpriseReview',new Map<String,Object>{'recordId'=>recordId});
        if (rows.isEmpty()) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        String goals=((HR_Performance_Review__c)rows[0]).HR_Goals_JSON__c;
        return String.isBlank(goals)?new List<String>():(List<String>)JSON.deserialize(goals,List<String>.class);
    }
    @AuraEnabled(cacheable=true) public static Map<String,String> workflow() {
        Map<String,String> result=new Map<String,String>();for(String key : new List<String>{'ReviewDraft','TrainingEnrolled','EnrollmentRunning','CoursePublished','CourseRunning'}){result.put(key,HR_ConfigService.getText(key));}return result;
    }
    @AuraEnabled(cacheable=true) public static List<SObject> tracking() {
        return HR_DynamicSelector.executeQuery('EnterpriseMyTraining',new Map<String,Object>{'employeeId'=>HR_Operations.identity().Id});
    }
    @AuraEnabled(cacheable=true) public static List<Map<String,Object>> myLearning() {
        List<SObject> entries=tracking();Set<Id> ids=new Set<Id>();
        for(SObject row:entries){ids.add(((HR_Course_Enrollment__c)row).HR_Training_Course__c);}ids.remove(null);
        List<SObject> courses=ids.isEmpty()?new List<SObject>():HR_DynamicSelector.executeQuery('EnterpriseTrainingNames',new Map<String,Object>{'ids'=>ids});
        Map<Id,SObject> names=new Map<Id,SObject>(courses);List<Map<String,Object>> result=new List<Map<String,Object>>();
        for(SObject row:entries){HR_Course_Enrollment__c entry=(HR_Course_Enrollment__c)row;SObject course=names.get(entry.HR_Training_Course__c);
            result.add(new Map<String,Object>{'Id'=>entry.Id,'courseName'=>course==null?entry.Name:course.get('Name'),'HR_Training_Course__c'=>entry.HR_Training_Course__c,
                'HR_Status__c'=>entry.HR_Status__c,'HR_Completion_Date__c'=>entry.HR_Completion_Date__c,'HR_Score__c'=>entry.HR_Score__c});}
        return result;
    }
    @AuraEnabled public static void advance(Id enrollmentId,Boolean finish,Decimal score) {
        List<SObject> rows=HR_DynamicSelector.lockRows('EnterpriseMyEnrollment',new Map<String,Object>{'recordId'=>enrollmentId,'employeeId'=>HR_Operations.identity().Id});
        if (rows.isEmpty() || finish==null) { throw HR_Operations.problem(System.Label.HR_CAP_ERR_PROGRESS); }
        HR_Course_Enrollment__c before=(HR_Course_Enrollment__c)rows[0]; String running=HR_ConfigService.getText('EnrollmentRunning');
        if (before.HR_Status__c!=(finish?running:HR_ConfigService.getText('TrainingEnrolled')) || (finish && !validScore(score))) { throw HR_Operations.problem(System.Label.HR_CAP_ERR_PROGRESS); }
        HR_Course_Enrollment__c change=new HR_Course_Enrollment__c(Id=enrollmentId,HR_Status__c=finish?HR_ConfigService.getText('EnrollmentDone'):running);
        if (finish) { change.HR_Completion_Date__c=Date.today();change.HR_Score__c=score; }
        HR_Operations.save(change,System.Label.HR_CAP_ERR_PROGRESS);
    }
    private static Boolean validScore(Decimal score) {
        HR_System_Config__mdt low=HR_System_Config__mdt.getInstance('MinScore'), high=HR_System_Config__mdt.getInstance('MaxScore');
        if (low==null || high==null || !low.Is_Active__c || !high.Is_Active__c || low.Numeric_Value__c==null || high.Numeric_Value__c==null) { throw HR_Exception.invalidConfig(); }
        return score!=null && score>=low.Numeric_Value__c && score<=high.Numeric_Value__c;
    }
    @AuraEnabled public static Id saveReview(HR_Performance_Review__c input,List<String> goals,Boolean complete) {
        if (!FeatureManagement.checkPermission('HR_Review_Performance') || input==null || complete==null || String.isBlank(input.HR_Cycle_Name__c) ||
            String.isBlank(input.HR_Review_Type__c) || goals==null || (complete && goals.isEmpty()) ||
            ((complete || input.HR_Overall_Score__c!=null) && !validScore(input.HR_Overall_Score__c)) ||
            (input.HR_Self_Score__c!=null && !validScore(input.HR_Self_Score__c)) || (input.HR_Manager_Score__c!=null && !validScore(input.HR_Manager_Score__c))) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        for (String goal : goals) { if (String.isBlank(goal)) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); } }
        String serialized=JSON.serialize(goals);
        String draft=HR_ConfigService.getText('ReviewDraft');
        HR_Performance_Review__c entry=new HR_Performance_Review__c(Id=input.Id,HR_Cycle_Name__c=input.HR_Cycle_Name__c,HR_Review_Type__c=input.HR_Review_Type__c,
            HR_Overall_Score__c=input.HR_Overall_Score__c,HR_Goals_JSON__c=serialized,HR_Status__c=complete?HR_ConfigService.getText('ReviewComplete'):draft,
            HR_Period_Start__c=input.HR_Period_Start__c,HR_Period_End__c=input.HR_Period_End__c,HR_Self_Score__c=input.HR_Self_Score__c,HR_Manager_Score__c=input.HR_Manager_Score__c,
            HR_Strengths__c=input.HR_Strengths__c,HR_Areas_Improvement__c=input.HR_Areas_Improvement__c,HR_Action_Plan__c=input.HR_Action_Plan__c);
        if (serialized.length()>HR_Performance_Review__c.HR_Goals_JSON__c.getDescribe().getLength()) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        if (input.Id==null) {
            if (HR_DynamicSelector.executeQuery('EmployeeById',new Map<String,Object>{'employeeId'=>input.HR_Employee__c}).isEmpty()) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
            entry.HR_Employee__c=input.HR_Employee__c;entry.HR_Reviewer__c=UserInfo.getUserId();
        } else {
            List<SObject> found=HR_DynamicSelector.lockRows('EnterpriseReview',new Map<String,Object>{'recordId'=>input.Id});
            if (found.isEmpty()) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
            HR_Performance_Review__c before=(HR_Performance_Review__c)found[0];
            if (before.HR_Status__c!=draft || (before.HR_Reviewer__c!=UserInfo.getUserId() && !FeatureManagement.checkPermission('HR_Manage_Enterprise'))) { throw HR_Operations.problem(System.Label.HR_DES_ERR_REVIEW); }
        }
        HR_Operations.save(entry,System.Label.HR_DES_ERR_REVIEW);HR_PayrollData.evidence(entry,input.Id==null?'AuditCreate':'AuditUpdate');return entry.Id;
    }
}