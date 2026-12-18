public with sharing class HR_ContractApprovalService implements HR_ITriggerHandler {
    private static Id writing,finalEmployee;
    private static String outcome;
    public static Boolean finalizing(Id employee){return finalEmployee!=null && employee==finalEmployee;}
    public static Boolean changing(Id contract){return writing!=null && writing==contract;}
    private static AuraHandledException denied(){return HR_Operations.problem(System.Label.HR_APR_ERR_CONTRACT);}
    private static String state(String key){return HR_PolicyService.stage(key);}
    @AuraEnabled(cacheable=true) public static Map<String,Object> statuses(){return HR_PolicyService.settings('ApprovalTokens');}
    private static HR_Contract__c header(Id recordId,Boolean lockIt){Map<String,Object> bind=new Map<String,Object>{'recordId'=>recordId};List<SObject> rows=lockIt?HR_DynamicSelector.lockRows('ApprovalHeader',bind):HR_DynamicSelector.executeQuery('ApprovalHeader',bind);if(rows.isEmpty()){throw denied();}return (HR_Contract__c)rows[0];}
    private static HR_Employee__c employee(Id idValue){List<SObject> rows=HR_DynamicSelector.executeQuery('ApprovalOrg',new Map<String,Object>{'ids'=>new Set<Id>{idValue}});if(rows.isEmpty()){throw denied();}return (HR_Employee__c)rows[0];}
    private static HR_Policy_Config__c policy(HR_Employee__c staff){return HR_PolicyService.policy('PolicyFlow',HR_PolicyService.siteCountry(staff.HR_Branch__c));}
    private static HR_Contract_Approval__c step(Id contract,String role,Id actor,String address){if((actor==null)==String.isBlank(address)){throw denied();}return new HR_Contract_Approval__c(HR_Contract__c=contract,HR_Role_Label__c=role,HR_Approver_User__c=actor,HR_Approver_Email__c=actor==null?address.trim().toLowerCase():null,HR_Status__c=state('pending'));}
    private static List<HR_Contract_Approval__c> required(HR_Contract__c contract,HR_Employee__c staff,HR_Policy_Config__c rules){
        List<HR_Contract_Approval__c> result=new List<HR_Contract_Approval__c>();
        if(rules.HR_Department_Stage__c){List<SObject> units=HR_DynamicSelector.executeQuery('ApprovalManager',new Map<String,Object>{'recordId'=>staff.HR_Department__c});if(units.isEmpty()){throw denied();}List<SObject> people=HR_DynamicSelector.executeQuery('ApprovalIdentity',new Map<String,Object>{'recordId'=>((HR_Department__c)units[0]).HR_Manager__c});if(people.isEmpty()){throw denied();}HR_Employee__c lead=(HR_Employee__c)people[0];result.add(step(contract.Id,System.Label.HR_APR_LBL_MANAGER,lead.HR_User__c,lead.HR_User__c==null?lead.HR_Email__c:null));}
        if(rules.HR_HR_Stage__c){result.add(step(contract.Id,System.Label.HR_APR_LBL_HR,rules.HR_HR_User__c,null));}if(rules.HR_Director_Stage__c){result.add(step(contract.Id,System.Label.HR_APR_LBL_DIRECTOR,rules.HR_Director_User__c,null));}return result;
    }
    @AuraEnabled(cacheable=true) public static List<HR_Contract_Approval__c> preview(Id recordId){HR_PolicyService.authorize();HR_Contract__c contract=header(recordId,false);HR_Employee__c staff=employee(contract.HR_Employee__c);return required(contract,staff,policy(staff));}
    @AuraEnabled(cacheable=true) public static List<SObject> queue(Id recordId){header(recordId,false);return HR_PayrollData.window('ApprovalQueue',new Map<String,Object>{'recordId'=>recordId});}
    private class Additional {public Id userId;public String email;}
    @AuraEnabled public static void submit(Id recordId,Decimal salary,String observations,String additionalJson){
        HR_PolicyService.authorize();HR_Contract__c contract=header(recordId,true);if(contract.HR_Status__c!=HR_ConfigService.getText('ContractDraft') || (contract.HR_Approval_Status__c!=null && contract.HR_Approval_Status__c!=state('draft')) || salary==null || salary<=0){throw denied();}
        HR_Employee__c staff=employee(contract.HR_Employee__c);HR_Policy_Config__c rules=policy(staff);List<HR_Contract_Approval__c> steps=required(contract,staff,rules);
        if(String.isNotBlank(additionalJson)){for(Additional extra:(List<Additional>)JSON.deserializeStrict(additionalJson,List<Additional>.class)){steps.add(step(recordId,System.Label.HR_APR_LBL_EXTRA,extra.userId,extra.email));}}
        if(steps.isEmpty() || steps.size()>Integer.valueOf(HR_ConfigService.getText('ApprovalMax')) || !queue(recordId).isEmpty()){throw denied();}
        Set<Id> actors=new Set<Id>();Set<String> addresses=new Set<String>();Integer sequence=0;
        for(HR_Contract_Approval__c item:steps){item.HR_Sequence__c=++sequence;if(item.HR_Approver_User__c!=null){if(item.HR_Approver_User__c==UserInfo.getUserId() || !actors.add(item.HR_Approver_User__c)){throw denied();}}else if(!addresses.add(item.HR_Approver_Email__c)){throw denied();}}
        if(!actors.isEmpty() && HR_DynamicSelector.executeQuery('ApprovalUsers',new Map<String,Object>{'ids'=>actors,'active'=>true}).size()!=actors.size()){throw denied();}
        List<SObject> types=HR_DynamicSelector.executeQuery('LeaveNotification',new Map<String,Object>{'key'=>state('notice')});if(types.isEmpty()){throw denied();}
        Savepoint checkpoint=Database.setSavepoint();writing=recordId;try{contract=new HR_Contract__c(Id=recordId,HR_Approval_Status__c=state('open'),HR_Proposed_Salary__c=salary,HR_Submitted_By__c=UserInfo.getUserId(),HR_Notice_Type__c=String.valueOf(types[0].Id));if(String.isNotBlank(observations)){contract.HR_Notes__c=observations;}HR_Operations.save(contract,System.Label.HR_APR_ERR_CONTRACT);notify(steps[0],contract,rules,null);HR_Operations.saveAll(steps,System.Label.HR_APR_ERR_CONTRACT);HR_PayrollData.evidence(contract,'AuditUpdate');}catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{writing=null;Database.releaseSavepoint(checkpoint);}
    }
    private static void notify(HR_Contract_Approval__c target,HR_Contract__c contract,HR_Policy_Config__c rules,Id decided){
        Set<Id> users=new Set<Id>{contract.HR_Submitted_By__c,target.HR_Approver_User__c,decided};users.remove(null);
        if(rules.HR_Notify_Internal__c && !users.isEmpty()){Messaging.CustomNotification msg=new Messaging.CustomNotification();msg.setNotificationTypeId(contract.HR_Notice_Type__c);msg.setTargetId(contract.Id);msg.setTitle(System.Label.HR_APR_HDR_CONTRACT);msg.setBody(System.Label.HR_APR_MSG_CONTRACT);Set<String> ids=new Set<String>();for(Id actor:users){ids.add(String.valueOf(actor));}msg.send(ids);target.HR_Notice_Sent__c=true;}
        if(rules.HR_Notify_Email__c){List<Messaging.SingleEmailMessage> mail=new List<Messaging.SingleEmailMessage>();for(Id actor:users){Messaging.SingleEmailMessage msg=message();msg.setTargetObjectId(actor);mail.add(msg);}if(target.HR_Approver_User__c==null && String.isNotBlank(target.HR_Approver_Email__c)){Messaging.SingleEmailMessage msg=message();msg.setToAddresses(new List<String>{target.HR_Approver_Email__c});mail.add(msg);}for(Messaging.SendEmailResult result:Messaging.sendEmail(mail,true)){if(!result.isSuccess()){throw denied();}}target.HR_Email_Sent__c=true;}
    }
    private static Messaging.SingleEmailMessage message(){Messaging.SingleEmailMessage msg=new Messaging.SingleEmailMessage();msg.setSaveAsActivity(false);msg.setSubject(System.Label.HR_APR_HDR_CONTRACT);msg.setPlainTextBody(System.Label.HR_APR_MSG_CONTRACT);return msg;}
    @AuraEnabled public static void decide(Id recordId,Id stepId,Boolean approve,String observations){operate(recordId,stepId,approve,null,observations);}
    @AuraEnabled public static void reassign(Id recordId,Id stepId,Id newUser,String observations){HR_PolicyService.authorize();if(newUser==null || String.isBlank(observations)){throw denied();}operate(recordId,stepId,null,newUser,observations);}
    private static void operate(Id recordId,Id stepId,Boolean approve,Id newUser,String note){
        HR_Contract__c contract=header(recordId,true);if(contract.HR_Approval_Status__c!=state('open')){throw denied();}List<SObject> rows=queue(recordId);List<HR_Contract_Approval__c> pending=new List<HR_Contract_Approval__c>();Set<Id> assigned=new Set<Id>();for(SObject row:rows){HR_Contract_Approval__c item=(HR_Contract_Approval__c)row;assigned.add(item.HR_Approver_User__c);if(item.HR_Status__c==state('pending')){pending.add(item);}}
        if(pending.isEmpty() || pending[0].Id!=stepId){throw denied();}HR_Contract_Approval__c first=pending[0];HR_Policy_Config__c rules=policy(employee(contract.HR_Employee__c));Id actor=UserInfo.getUserId();
        if(newUser!=null){if(newUser==contract.HR_Submitted_By__c || assigned.contains(newUser) || HR_DynamicSelector.executeQuery('ApprovalUsers',new Map<String,Object>{'ids'=>new Set<Id>{newUser},'active'=>true}).isEmpty()){throw denied();}}
        else if(approve==null || actor!=first.HR_Approver_User__c || actor==contract.HR_Submitted_By__c || (!approve && String.isBlank(note))){throw denied();}
        Savepoint checkpoint=Database.setSavepoint();writing=recordId;try{
            HR_Contract_Approval__c change=new HR_Contract_Approval__c(Id=stepId,HR_Observations__c=note);HR_Contract_Approval__c recipient=first;
            if(newUser!=null){change.HR_Approver_User__c=newUser;change.HR_Approver_Email__c=null;recipient=change;}
            else{change.HR_Status__c=state(approve?'yes':'no');change.HR_Decision_Date__c=System.now();if(!approve || pending.size()==1){outcome=change.HR_Status__c;if(approve){finalEmployee=contract.HR_Employee__c;}}else{recipient=pending[1];}}
            notify(recipient,contract,rules,newUser==null?actor:null);List<HR_Contract_Approval__c> changes=new List<HR_Contract_Approval__c>{change};if(recipient.Id!=stepId){changes.add(new HR_Contract_Approval__c(Id=recipient.Id,HR_Notice_Sent__c=recipient.HR_Notice_Sent__c,HR_Email_Sent__c=recipient.HR_Email_Sent__c));}else{change.HR_Notice_Sent__c=recipient.HR_Notice_Sent__c;change.HR_Email_Sent__c=recipient.HR_Email_Sent__c;}
            HR_Operations.saveAll(changes,System.Label.HR_APR_ERR_CONTRACT);HR_PayrollData.evidence(change,'AuditUpdate');
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{writing=null;outcome=null;finalEmployee=null;Database.releaseSavepoint(checkpoint);}
    }
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation op,List<SObject> fresh,List<SObject> oldRows){List<SObject> rows=fresh==null?oldRows:fresh;for(SObject row:rows){HR_Contract_Approval__c item=(HR_Contract_Approval__c)row;if(op==System.TriggerOperation.BEFORE_DELETE || !changing(item.HR_Contract__c)){item.addError(System.Label.HR_APR_ERR_CONTRACT);}else if(outcome!=null && item.HR_Status__c==outcome){item.HR_Outcome__c=outcome;}}}
}