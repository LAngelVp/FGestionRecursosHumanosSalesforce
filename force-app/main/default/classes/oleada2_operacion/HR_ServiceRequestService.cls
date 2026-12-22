public with sharing class HR_ServiceRequestService implements HR_ITriggerHandler {
    private static Boolean writing=false;
    public static String state(String key){return (String)HR_PolicyService.settings('CoreStates').get(key);}
    @AuraEnabled(cacheable=true) public static Map<String,String> workflow(){return new Map<String,String>{'open'=>state('open'),'review'=>state('review'),'approved'=>state('yes'),'letter'=>state('letter')};}
    public static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_CORE_ERR_DATA);}
    public static List<SObject> window(String plan,Map<String,Object> binds){
        List<SObject> rows=HR_DynamicSelector.executeQuery(plan,binds);
        if(rows.size()>=HR_Query_Config__mdt.getInstance(plan).Query_Limit__c){throw invalid();}return rows;
    }
    @AuraEnabled(cacheable=true) public static List<SObject> employees(){
        return FeatureManagement.checkPermission('HR_Manage_Enterprise')?window('CoreStaff',new Map<String,Object>{'active'=>HR_ConfigService.getText('ActiveEmployee')}):HR_VacationService.beneficiaries();
    }
    @AuraEnabled(cacheable=true) public static List<SObject> requests(){
        return window('CoreRequests',new Map<String,Object>{'ids'=>new Map<Id,SObject>(employees()).keySet()});
    }
    @AuraEnabled(cacheable=true) public static List<SObject> acts(Id employeeId){
        if(!HR_Disciplinary_Action__c.SObjectType.getDescribe().isAccessible()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        return window('CoreActs',new Map<String,Object>{'entry'=>employeeId});
    }
    @AuraEnabled public static Id submit(Id employeeId,String requestType,String details,String proposedValue){
        HR_TeamOperations.authorize(employeeId);
        List<SObject> staff=HR_DynamicSelector.executeQuery('CoreActiveEmployee',new Map<String,Object>{'entry'=>employeeId,'active'=>HR_ConfigService.getText('ActiveEmployee')});
        if(staff.isEmpty() || String.isBlank(requestType) || String.isBlank(details)){throw invalid();}
        HR_Service_Request__c record=new HR_Service_Request__c(HR_Employee__c=employeeId,HR_Request_Type__c=requestType,HR_Details__c=details,HR_Proposed_Value__c=proposedValue);
        writing=true;try{HR_Operations.save(record,System.Label.HR_CORE_ERR_DATA);HR_PayrollData.evidence(record,'AuditCreate');return record.Id;}finally{writing=false;}
    }
    public static HR_Service_Request__c byId(Id entry,Boolean locked){
        Map<String,Object> args=new Map<String,Object>{'entry'=>entry};
        List<SObject> rows=locked?HR_DynamicSelector.lockRows('CoreService',args):HR_DynamicSelector.executeQuery('CoreService',args);
        if(rows.isEmpty()){throw invalid();}return (HR_Service_Request__c)rows[0];
    }
    @AuraEnabled public static void resolve(Id requestId,String decision,String notes){
        HR_PolicyService.authorize();HR_Service_Request__c record=byId(requestId,true);
        if(!new Set<String>{state('open'),state('review')}.contains(record.HR_Status__c) || !new Set<String>{'yes','no','review'}.contains(decision) || record.HR_Status__c==state(decision)){throw invalid();}
        Savepoint checkpoint=Database.setSavepoint();writing=true;
        try{
            if(decision=='yes'){applyProposal(record);}
            HR_Operations.save(new HR_Service_Request__c(Id=record.Id,HR_Status__c=state(decision),HR_Resolution_Notes__c=notes),System.Label.HR_CORE_ERR_DATA);
            HR_PayrollData.evidence(record,decision=='yes'?'AuditApprove':'AuditUpdate');
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{writing=false;Database.releaseSavepoint(checkpoint);}
    }
    private static void applyProposal(HR_Service_Request__c record){
        if(record.HR_Request_Type__c!=state('address') && record.HR_Request_Type__c!=state('contact')){return;}
        String value=record.HR_Proposed_Value__c?.trim();if(String.isBlank(value)){throw invalid();}
        HR_Employee__c employee=new HR_Employee__c(Id=record.HR_Employee__c);Schema.SObjectField target;
        if(record.HR_Request_Type__c==state('address')){target=HR_Employee__c.HR_Address__c;}
        else if(value.contains('@')){target=HR_Employee__c.HR_Email__c;}
        else{if(!Pattern.matches('^[+0-9() .-]+$',value) || !Pattern.matches('.*[0-9].*',value)){throw invalid();}target=HR_Employee__c.HR_Phone__c;}
        if(value.length()>target.getDescribe().getLength()){throw invalid();}employee.put(target,value);
        HR_Operations.save(employee,System.Label.HR_CORE_ERR_DATA);
        HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=employee.getSObjectType().getDescribe().getName(),HR_Record_Id__c=employee.Id,HR_Action__c=HR_ConfigService.getText('AuditUpdate'),HR_Executed_By__c=UserInfo.getUserId(),HR_Timestamp__c=System.now(),HR_Field_Changes_JSON__c=JSON.serialize(new List<String>{target.getDescribe().getName()}))});
    }
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation operation,List<SObject> rows,List<SObject> oldRows){
        for(SObject item:rows==null?oldRows:rows){
            if(item instanceof HR_Disciplinary_Action__c){
                HR_Disciplinary_Action__c act=(HR_Disciplinary_Action__c)item;
                if(operation==System.TriggerOperation.BEFORE_DELETE || String.isBlank(act.HR_Description__c)){act.addError(System.Label.HR_CORE_ERR_DATA);}
                else if(operation==System.TriggerOperation.BEFORE_INSERT){act.HR_Reported_By__c=UserInfo.getUserId();}
            }else{
                HR_Service_Request__c record=(HR_Service_Request__c)item;
                if(!writing || String.isBlank(record.HR_Details__c)){record.addError(System.Label.HR_CORE_ERR_ACCESS);}
                else if(operation==System.TriggerOperation.BEFORE_INSERT){record.HR_Requested_By__c=UserInfo.getUserId();record.HR_Status__c=state('open');}
                else if(record.HR_Status__c!=state('review')){record.HR_Resolved_By__c=UserInfo.getUserId();record.HR_Resolved_Date__c=System.now();}
            }
        }
    }
}