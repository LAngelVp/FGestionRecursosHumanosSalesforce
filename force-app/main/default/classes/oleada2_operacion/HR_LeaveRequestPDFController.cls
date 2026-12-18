public with sharing class HR_LeaveRequestPDFController {
    public HR_Policy_Config__c company {get;private set;}
    public HR_Leave_Request__c leave {get;private set;}
    public String employeeName {get;private set;}public String branch {get;private set;}public String department {get;private set;}
    public String manager {get;private set;}public String people {get;private set;}public String requester {get;private set;}
    public HR_LeaveRequestPDFController(){
        Id recordId=(Id)ApexPages.currentPage().getParameters().get('id');List<SObject> rows=HR_DynamicSelector.executeQuery('LeavePrint',new Map<String,Object>{'requestId'=>recordId});
        if(rows.isEmpty()){throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);}leave=(HR_Leave_Request__c)rows[0];
        List<SObject> staff=HR_DynamicSelector.executeQuery('OperationEmployee',new Map<String,Object>{'employeeId'=>leave.HR_Employee__c});
        if(staff.isEmpty() || leave.HR_Status__c!=HR_ConfigService.getText('ApprovedStage')){throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);}
        HR_Employee__c employee=(HR_Employee__c)staff[0];Id actor=UserInfo.getUserId();Set<Id> parties=new Set<Id>{employee.HR_User__c,leave.HR_Requested_By__c,leave.HR_Manager_Decided_By__c,leave.HR_HR_Decided_By__c};
        if(!parties.contains(actor) && !FeatureManagement.checkPermission('HR_Approve_Leave')){if(!FeatureManagement.checkPermission('HR_Delegate_Leave') || !new Map<Id,SObject>(HR_VacationService.beneficiaries()).containsKey(employee.Id)){throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);}}
        employeeName=String.join(new List<String>{employee.HR_First_Name__c,employee.HR_Last_Name__c},' ').trim();
        company=HR_CommercialPayroll.brand(HR_PolicyService.siteCountry(employee.HR_Branch__c));
        department=lookupName('EnterpriseDepartments',employee.HR_Department__c);branch=lookupName('BranchNames',employee.HR_Branch__c);
        parties.remove(null);List<SObject> users=HR_DynamicSelector.executeQuery('LeaveUserNames',new Map<String,Object>{'ids'=>parties});Map<Id,String> names=new Map<Id,String>();
        for(SObject item:users){names.put(item.Id,((User)item).Name);}manager=names.get(leave.HR_Manager_Decided_By__c);people=names.get(leave.HR_HR_Decided_By__c);requester=names.get(leave.HR_Requested_By__c);
    }
    private static String lookupName(String plan,Id idValue){if(idValue==null){return null;}List<SObject> rows=HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'ids'=>new Set<Id>{idValue}});return rows.isEmpty()?null:(String)rows[0].get('Name');}
    @AuraEnabled(cacheable=true) public static Map<String,String> printSettings(){return new Map<String,String>{'approved'=>HR_ConfigService.getText('ApprovedStage'),'path'=>HR_ConfigService.getText('LeavePdfPath')};}
}