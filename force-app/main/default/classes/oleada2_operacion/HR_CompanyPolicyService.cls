public with sharing class HR_CompanyPolicyService implements HR_ITriggerHandler {
    private static String acceptingKey;
    private static Map<String,HR_Policy_Ack__c> migrating;
    private static Boolean publishing=false;
    private static String method;
    @AuraEnabled(cacheable=true) public static List<SObject> policies(){
        return HR_ServiceRequestService.window('CorePolicyList',new Map<String,Object>{'active'=>true,'today'=>Date.today()});
    }
    public static HR_Company_Policy__c published(Id policyId){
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
        if(!staff.isEmpty()){for(SObject item:HR_ServiceRequestService.window('CoreAcks',new Map<String,Object>{'entry'=>policyId,'ids'=>staff})){accepted.add(((HR_Employee_Policy_Ack__c)item).HR_Employee__c);}}
        return new Map<String,Integer>{'accepted'=>accepted.size(),'total'=>staff.size()};
    }
    @AuraEnabled public static Id accept(Id policyId,Id employeeId,String pin){
        published(policyId);HR_Employee__c actor=HR_Operations.identity();Id target=employeeId==null?actor.Id:employeeId;Boolean delegated=target!=actor.Id;
        if(delegated && (!FeatureManagement.checkPermission('HR_Delegate_Leave') || !new Map<Id,SObject>(HR_VacationService.beneficiaries()).containsKey(target))){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        if(HR_DynamicSelector.executeQuery('CoreActiveEmployee',new Map<String,Object>{'entry'=>target,'active'=>HR_ConfigService.getText('ActiveEmployee')}).isEmpty()){throw HR_ServiceRequestService.invalid();}
        if(delegated && !HR_PinService.verify(target,pin)){return null;}
        HR_Employee_Policy_Ack__c ack=new HR_Employee_Policy_Ack__c(HR_Company_Policy__c=policyId,HR_Employee__c=target);
        Savepoint checkpoint=Database.setSavepoint();acceptingKey=ackKey(policyId,target);method=HR_ServiceRequestService.state(delegated?'delegate':'own');try{
            List<Database.SaveResult> results=Database.insert(new List<HR_Employee_Policy_Ack__c>{ack},false,AccessLevel.USER_MODE);
            for(Database.SaveResult result:results){if(!result.isSuccess()){for(Database.Error error:result.getErrors()){if(error.getStatusCode()==StatusCode.DUPLICATE_VALUE){throw HR_Operations.problem(System.Label.HR_CORE_ERR_DUPLICATE);}}throw HR_ServiceRequestService.invalid();}}
            HR_PayrollData.evidence(ack,'AuditCreate');return ack.Id;
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{acceptingKey=null;method=null;Database.releaseSavepoint(checkpoint);}
    }
    private static String ackKey(Id policyId,Id employeeId){return String.valueOf(policyId)+'-'+String.valueOf(employeeId);}
    public static Integer verifyBeneficiaries(Set<Id> employees){
        HR_PolicyService.authorize();if(employees==null || employees.isEmpty() || employees.contains(null)){throw HR_ServiceRequestService.invalid();}
        Map<String,Object> args=new Map<String,Object>{'ids'=>employees};Set<String> keys=new Set<String>();
        Set<String> methods=new Set<String>{HR_ServiceRequestService.state('own'),HR_ServiceRequestService.state('delegate')};
        for(SObject item:HR_ServiceRequestService.window('CoreAckStaff',args)){
            HR_Employee_Policy_Ack__c ack=(HR_Employee_Policy_Ack__c)item;
            if(ack.HR_Company_Policy__c==null || !employees.contains(ack.HR_Employee__c) || ack.HR_Key__c!=ackKey(ack.HR_Company_Policy__c,ack.HR_Employee__c) || !keys.add(ack.HR_Key__c) || ack.HR_Accepted_By__c==null || ack.HR_Accepted_At__c==null || !methods.contains(ack.HR_Method__c)){throw HR_ServiceRequestService.invalid();}
        }
        List<SObject> history=HR_ServiceRequestService.window('CoreAckArchivedStaff',args);
        if(!history.isEmpty() && (Integer)reconcile(history,true).get('missing')!=0){throw HR_ServiceRequestService.invalid();}return keys.size();
    }
    public static Map<String,Object> reconcilePage(Id afterId,Boolean verifyOnly){
        HR_PolicyService.authorize();if(verifyOnly==null || (afterId!=null && afterId.getSObjectType()!=HR_Policy_Ack__c.SObjectType)){throw HR_ServiceRequestService.invalid();}
        List<SObject> history=HR_DynamicSelector.executeQuery('CoreAckHistory',new Map<String,Object>{'afterId'=>afterId});
        return reconcile(history,verifyOnly);
    }
    @TestVisible private static Map<String,Object> reconcile(List<SObject> history,Boolean verifyOnly){
        Map<String,HR_Policy_Ack__c> originals=new Map<String,HR_Policy_Ack__c>();Id cursor;
        for(SObject item:history){HR_Policy_Ack__c old=(HR_Policy_Ack__c)item;cursor=old.Id;String key=ackKey(old.HR_Company_Policy__c,old.HR_Employee__c);
            if(old.HR_Employee__c==null || old.HR_Company_Policy__c==null || old.HR_Accepted_By__c==null || old.HR_Accepted_At__c==null || String.isBlank(old.HR_Method__c) || originals.containsKey(key)){throw HR_ServiceRequestService.invalid();}
            originals.put(key,old);
        }
        if(!originals.isEmpty()){
            for(SObject item:HR_DynamicSelector.executeQuery('CoreAckKeys',new Map<String,Object>{'keys'=>originals.keySet()})){
                HR_Employee_Policy_Ack__c row=(HR_Employee_Policy_Ack__c)item;HR_Policy_Ack__c old=originals.remove(row.HR_Key__c);
                if(old==null || row.HR_Employee__c!=old.HR_Employee__c || row.HR_Company_Policy__c!=old.HR_Company_Policy__c || row.HR_Accepted_By__c!=old.HR_Accepted_By__c || row.HR_Accepted_At__c!=old.HR_Accepted_At__c || row.HR_Method__c!=old.HR_Method__c){throw HR_ServiceRequestService.invalid();}
            }
        }
        if(!verifyOnly && !originals.isEmpty()){
            List<SObject> pending=new List<SObject>();for(HR_Policy_Ack__c old:originals.values()){pending.add(new HR_Employee_Policy_Ack__c(HR_Company_Policy__c=old.HR_Company_Policy__c,HR_Employee__c=old.HR_Employee__c));}
            Savepoint checkpoint=Database.setSavepoint();migrating=originals;try{HR_Operations.saveAll(pending,System.Label.HR_CORE_ERR_DATA);}
            catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{migrating=null;Database.releaseSavepoint(checkpoint);}
        }
        return new Map<String,Object>{'examined'=>history.size(),'missing'=>originals.size(),'written'=>verifyOnly?0:originals.size(),'cursor'=>cursor,'done'=>history.size()<HR_Query_Config__mdt.getInstance('CoreAckHistory').Query_Limit__c};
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
            }else if(item instanceof HR_Employee_Policy_Ack__c){
                HR_Employee_Policy_Ack__c ack=(HR_Employee_Policy_Ack__c)item;String key=ackKey(ack.HR_Company_Policy__c,ack.HR_Employee__c);
                HR_Policy_Ack__c old=migrating==null?null:migrating.get(key);
                if(operation!=System.TriggerOperation.BEFORE_INSERT || (old==null && key!=acceptingKey)){ack.addError(System.Label.HR_CORE_ERR_ACCESS);}
                else{ack.HR_Key__c=key;ack.HR_Accepted_At__c=old==null?System.now():old.HR_Accepted_At__c;ack.HR_Accepted_By__c=old==null?UserInfo.getUserId():old.HR_Accepted_By__c;ack.HR_Method__c=old==null?method:old.HR_Method__c;}
            }else{
                item.addError(System.Label.HR_CORE_ERR_ACCESS);
            }
        }
    }
}