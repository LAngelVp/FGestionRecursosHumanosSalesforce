public with sharing class HR_ContractHandler implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));
    }
    public void handle(System.TriggerOperation operation,List<SObject> newRows,List<SObject> oldRows) {
        String draft=HR_ConfigService.getText('ContractDraft'),active=HR_ConfigService.getText('ContractActive'),signed=HR_ConfigService.getText('ContractSigned');
        String expired=HR_ConfigService.getText('ContractExpired'),terminated=HR_ConfigService.getText('ContractEnded');
        Map<Id,SObject> previous=oldRows==null?new Map<Id,SObject>():new Map<Id,SObject>(oldRows); List<SObject> logs=new List<SObject>();
        String action=HR_ConfigService.getText(oldRows==null?'AuditCreate':'AuditUpdate');
        for (SObject row : newRows) {
            HR_Contract__c item=(HR_Contract__c)row; HR_Contract__c before=(HR_Contract__c)previous.get(item.Id);
            String prior=before==null || String.isBlank(before.HR_Status__c)?draft:before.HR_Status__c;
            if (operation==System.TriggerOperation.BEFORE_INSERT || operation==System.TriggerOperation.BEFORE_UPDATE) {
                if (String.isBlank(item.HR_Status__c) && (before==null || String.isBlank(before.HR_Status__c))) { item.HR_Status__c=draft; }
                String next=item.HR_Status__c;
                Boolean allowed=before==null?next==draft:next==prior || (prior==draft && next==active) || (prior==active && new Set<String>{signed,expired,terminated}.contains(next)) || (prior==signed && new Set<String>{expired,terminated}.contains(next));
                if (!allowed || (next==expired && prior!=expired && (item.HR_End_Date__c==null || item.HR_End_Date__c>Date.today()))) { item.addError(System.Label.HR_EMP_ERR_TRANSITION); }
                if (next==signed && item.HR_Signed_Date__c==null) {
                    if (prior!=signed) { item.HR_Signed_Date__c=Date.today(); } else { item.addError(System.Label.HR_EMP_ERR_TRANSITION); }
                }
            } else {
                List<String> changes=HR_AuditService.changedFields(before,item,new List<Schema.SObjectField>{HR_Contract__c.HR_Status__c,HR_Contract__c.HR_Signed_Date__c,HR_Contract__c.HR_Base_Salary__c});
                if (!changes.isEmpty()) { logs.add(new HR_Audit_Log__c(HR_Object_Name__c=HR_Contract__c.SObjectType.getDescribe().getName(),HR_Record_Id__c=String.valueOf(item.Id),
                    HR_Action__c=action,HR_Field_Changes_JSON__c=JSON.serialize(changes),HR_Executed_By__c=UserInfo.getUserId(),HR_Timestamp__c=System.now())); }
            }
        }
        HR_AuditService.append(logs);
    }
    @AuraEnabled public static void transition(Id contractId,String status) {
        List<SObject> rows=HR_DynamicSelector.lockRows('EnterpriseContract',new Map<String,Object>{'recordId'=>contractId});
        if (rows.isEmpty()) { throw HR_Operations.problem(System.Label.HR_EMP_ERR_TRANSITION); }
        HR_Operations.save(new HR_Contract__c(Id=contractId,HR_Status__c=status),System.Label.HR_EMP_ERR_TRANSITION);
    }
    @AuraEnabled(cacheable=true) public static Map<String,String> stages() {
        Map<String,String> result=new Map<String,String>();
        for (String key : new List<String>{'ContractDraft','ContractActive','ContractSigned','ContractExpired','ContractEnded'}) { result.put(key,HR_ConfigService.getText(key)); }
        return result;
    }
}