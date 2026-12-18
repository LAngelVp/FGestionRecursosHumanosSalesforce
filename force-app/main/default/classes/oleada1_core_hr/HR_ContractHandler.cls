public with sharing class HR_ContractHandler implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));
    }
    public void handle(System.TriggerOperation operation,List<SObject> newRows,List<SObject> oldRows) {
        String draft=HR_ConfigService.getText('ContractDraft'),active=HR_ConfigService.getText('ContractActive'),signed=HR_ConfigService.getText('ContractSigned');
        String expired=HR_ConfigService.getText('ContractExpired'),terminated=HR_ConfigService.getText('ContractEnded');
        Map<Id,SObject> previous=oldRows==null?new Map<Id,SObject>():new Map<Id,SObject>(oldRows); List<SObject> logs=new List<SObject>();
        String action=HR_ConfigService.getText(oldRows==null?'AuditCreate':'AuditUpdate');
        Map<Id,Boolean> requiresFlow=new Map<Id,Boolean>();if(operation==System.TriggerOperation.BEFORE_UPDATE){Set<Id> checkIds=new Set<Id>();for(SObject row:newRows){HR_Contract__c item=(HR_Contract__c)row;HR_Contract__c old=(HR_Contract__c)previous.get(item.Id);if(item.HR_Status__c!=old.HR_Status__c && (item.HR_Status__c==active || item.HR_Status__c==signed)){checkIds.add(item.HR_Employee__c);}}
            if(!checkIds.isEmpty()){List<SObject> staff=HR_DynamicSelector.executeQuery('ApprovalOrg',new Map<String,Object>{'ids'=>checkIds});if(staff.size()!=checkIds.size()){throw HR_Exception.invalidConfig();}Set<Id> branchIds=new Set<Id>();for(SObject row:staff){Id branch=((HR_Employee__c)row).HR_Branch__c;if(branch!=null){branchIds.add(branch);}}Map<Id,String> sites=HR_PolicyService.sites(branchIds);Set<String> nations=new Set<String>(sites.values());nations.add(HR_PolicyService.country(null));Map<String,HR_Policy_Config__c> policies=HR_PolicyService.policies('PolicyFlow',nations);for(SObject row:staff){requiresFlow.put(row.Id,HR_PolicyService.enabled(policies.get(HR_PolicyService.country(sites.get(((HR_Employee__c)row).HR_Branch__c)))));}}
        }
        for (SObject row : newRows) {
            HR_Contract__c item=(HR_Contract__c)row; HR_Contract__c before=(HR_Contract__c)previous.get(item.Id);
            String prior=before==null || String.isBlank(before.HR_Status__c)?draft:before.HR_Status__c;
            if (operation==System.TriggerOperation.BEFORE_INSERT || operation==System.TriggerOperation.BEFORE_UPDATE) {
                if (String.isBlank(item.HR_Status__c) && (before==null || String.isBlank(before.HR_Status__c))) { item.HR_Status__c=draft; }
                String next=item.HR_Status__c;
                if(!HR_ContractApprovalService.changing(item.Id) && item.HR_Notice_Type__c!=before?.HR_Notice_Type__c){item.addError(System.Label.HR_APR_ERR_CONTRACT);}
                String approval=item.HR_Approval_Status__c,initial=HR_PolicyService.stage('draft'),accepted=HR_PolicyService.stage('yes');
                if(!HR_ContractApprovalService.changing(item.Id) && ((before==null && approval!=null && approval!=initial) || (before!=null && (approval!=before.HR_Approval_Status__c || item.HR_Submitted_By__c!=before.HR_Submitted_By__c || (approval!=null && approval!=initial && (item.HR_Proposed_Salary__c!=before.HR_Proposed_Salary__c || item.HR_Employee__c!=before.HR_Employee__c || item.HR_Base_Salary__c!=before.HR_Base_Salary__c)))))){item.addError(System.Label.HR_APR_ERR_CONTRACT);}
                if(next!=prior && (next==active || next==signed) && approval!=accepted && (requiresFlow.get(item.HR_Employee__c)==true || (approval!=null && approval!=initial))){item.addError(System.Label.HR_APR_ERR_CONTRACT);}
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