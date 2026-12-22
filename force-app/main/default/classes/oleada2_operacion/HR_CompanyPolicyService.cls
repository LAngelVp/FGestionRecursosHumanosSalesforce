public with sharing class HR_CompanyPolicyService implements HR_ITriggerHandler {
    private static Boolean acknowledging=false;
    private static Boolean publishing=false;
    private static String method;
    @AuraEnabled(cacheable=true) public static List<SObject> policies(){
        return HR_ServiceRequestService.window('CorePolicyList',new Map<String,Object>{'active'=>true,'today'=>Date.today()});
    }
    private static HR_Company_Policy__c published(Id policyId){
        List<SObject> rows=HR_DynamicSelector.executeQuery('CorePolicy',new Map<String,Object>{'entry'=>policyId});
        if(rows.isEmpty()){throw HR_ServiceRequestService.invalid();}HR_Company_Policy__c policy=(HR_Company_Policy__c)rows[0];
        if(!policy.HR_Is_Active__c || policy.HR_Publish_Date__c==null || policy.HR_Publish_Date__c>Date.today()){throw HR_ServiceRequestService.invalid();}return policy;
    }
    @AuraEnabled(cacheable=true) public static List<SObject> documents(Id policyId){
        published(policyId);Set<Id> ids=new Set<Id>();
        for(SObject item:HR_ServiceRequestService.window('CorePolicyLinks',new Map<String,Object>{'entry'=>policyId})){ids.add(((ContentDocumentLink)item).ContentDocumentId);}
        return ids.isEmpty()?new List<SObject>():HR_ServiceRequestService.window('CorePolicyFiles',new Map<String,Object>{'ids'=>ids});
    }
    @AuraEnabled public static Id publish(String title,String version,String category,Boolean mandatory,String summary,String fileName,String fileData){
        HR_PolicyService.authorize();if(String.isBlank(title)||String.isBlank(version)||String.isBlank(category)||String.isBlank(fileName)||!fileName.toLowerCase().endsWith('.pdf')){throw HR_ServiceRequestService.invalid();}
        Blob bytes=HR_EmployeeFiles.validated(fileName,fileData,false,true);
        Savepoint checkpoint=Database.setSavepoint();publishing=true;try{
            HR_Company_Policy__c policy=new HR_Company_Policy__c(Name=title,HR_Version__c=version,HR_Category__c=category,HR_Publish_Date__c=Date.today(),HR_Is_Mandatory__c=mandatory==true,HR_Is_Active__c=true,HR_Summary__c=summary);
            HR_Operations.save(policy,System.Label.HR_CORE_ERR_DATA);
            HR_Operations.save(new ContentVersion(Title=fileName,PathOnClient=fileName,VersionData=bytes,FirstPublishLocationId=policy.Id,SharingPrivacy='N'),System.Label.HR_CORE_ERR_DATA);
            HR_PayrollData.evidence(policy,'AuditCreate');return policy.Id;
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{publishing=false;Database.releaseSavepoint(checkpoint);}
    }
    @AuraEnabled(cacheable=true) public static Map<String,Integer> compliance(Id policyId){
        HR_PolicyService.authorize();published(policyId);Set<Id> staff=new Map<Id,SObject>(HR_ServiceRequestService.employees()).keySet();Set<Id> accepted=new Set<Id>();
        if(!staff.isEmpty()){for(SObject item:HR_ServiceRequestService.window('CoreAcks',new Map<String,Object>{'entry'=>policyId,'ids'=>staff})){accepted.add(((HR_Policy_Ack__c)item).HR_Employee__c);}}
        return new Map<String,Integer>{'accepted'=>accepted.size(),'total'=>staff.size()};
    }
    @AuraEnabled public static Id accept(Id policyId,Id employeeId,String pin){
        published(policyId);HR_Employee__c actor=HR_Operations.identity();Id target=employeeId==null?actor.Id:employeeId;Boolean delegated=target!=actor.Id;
        if(delegated && (!FeatureManagement.checkPermission('HR_Delegate_Leave') || !new Map<Id,SObject>(HR_VacationService.beneficiaries()).containsKey(target))){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        if(HR_DynamicSelector.executeQuery('CoreActiveEmployee',new Map<String,Object>{'entry'=>target,'active'=>HR_ConfigService.getText('ActiveEmployee')}).isEmpty()){throw HR_ServiceRequestService.invalid();}
        if(delegated && !HR_PinService.verify(target,pin)){return null;}
        HR_Policy_Ack__c ack=new HR_Policy_Ack__c(HR_Company_Policy__c=policyId,HR_Employee__c=target);
        acknowledging=true;method=HR_ServiceRequestService.state(delegated?'delegate':'own');try{
            List<Database.SaveResult> results=Database.insert(new List<HR_Policy_Ack__c>{ack},false,AccessLevel.USER_MODE);
            for(Database.SaveResult result:results){if(!result.isSuccess()){for(Database.Error error:result.getErrors()){if(error.getStatusCode()==StatusCode.DUPLICATE_VALUE){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}}throw HR_ServiceRequestService.invalid();}}
            HR_PayrollData.evidence(ack,'AuditCreate');return ack.Id;
        }finally{acknowledging=false;method=null;}
    }
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation operation,List<SObject> rows,List<SObject> oldRows){
        Map<Id,SObject> previous=oldRows==null?new Map<Id,SObject>():new Map<Id,SObject>(oldRows);
        for(SObject item:rows==null?oldRows:rows){
            if(item instanceof HR_Company_Policy__c){
                HR_Company_Policy__c policy=(HR_Company_Policy__c)item;
                if(operation!=System.TriggerOperation.BEFORE_DELETE){policy.HR_Publication_Level__c=policy.HR_Is_Active__c?1:0;}
                if(!FeatureManagement.checkPermission('HR_Manage_Enterprise') || (operation==System.TriggerOperation.BEFORE_INSERT && !publishing) || operation==System.TriggerOperation.BEFORE_DELETE || String.isBlank(policy.HR_Version__c) || policy.HR_Publish_Date__c==null || policy.HR_Publish_Date__c>Date.today()){policy.addError(System.Label.HR_CORE_ERR_DATA);}
                else if(previous.containsKey(policy.Id)){HR_Company_Policy__c old=(HR_Company_Policy__c)previous.get(policy.Id);if(old.Name!=policy.Name || old.HR_Version__c!=policy.HR_Version__c || old.HR_Summary__c!=policy.HR_Summary__c || old.HR_Category__c!=policy.HR_Category__c || old.HR_Publish_Date__c!=policy.HR_Publish_Date__c){policy.addError(System.Label.HR_CORE_ERR_DATA);}}
            }else{
                HR_Policy_Ack__c ack=(HR_Policy_Ack__c)item;
                if(!acknowledging || operation!=System.TriggerOperation.BEFORE_INSERT){ack.addError(System.Label.HR_CORE_ERR_ACCESS);}
                else{ack.HR_Key__c=HR_Operations.key(ack.HR_Company_Policy__c,ack.HR_Employee__c);ack.HR_Accepted_At__c=System.now();ack.HR_Accepted_By__c=UserInfo.getUserId();ack.HR_Method__c=method;}
            }
        }
    }
}