public with sharing class HR_EmployeeHandler implements HR_ITriggerHandler {
    private static Id rebinding,oldLogin,newLogin;
    public static void reassignIdentity(Id employeeId,Id expectedUser,Id replacement){
        HR_PolicyService.authorize();AuraHandledException denied=HR_Operations.problem(System.Label.HR_EMP_ERR_IDENTITY_CHANGE);
        if(employeeId==null || expectedUser==null || replacement==null || expectedUser==replacement || rebinding!=null){throw denied;}
        Map<String,Object> technical=new Map<String,Object>{'profile'=>UserInfo.getProfileId(),'yes'=>true};
        if(HR_DynamicSelector.executeQuery('IdentityFullReader',technical).isEmpty()){throw denied;}
        if(expectedUser!=UserInfo.getUserId() && HR_DynamicSelector.executeQuery('IdentityFileProfile',technical).isEmpty()){
            Set<Id> sets=new Map<Id,SObject>(HR_ServiceRequestService.window('IdentityFileSets',new Map<String,Object>{'yes'=>true,'no'=>false})).keySet();
            if(sets.isEmpty() || HR_DynamicSelector.executeQuery('CCEffectiveGrant',new Map<String,Object>{'users'=>new Set<Id>{UserInfo.getUserId()},'sets'=>sets,'active'=>true}).isEmpty()){throw denied;}
        }
        transitionIdentity(employeeId,expectedUser,replacement);
    }
    @TestVisible private static void transitionIdentity(Id employeeId,Id expectedUser,Id replacement){
        AuraHandledException denied=HR_Operations.problem(System.Label.HR_EMP_ERR_IDENTITY_CHANGE);
        List<SObject> staff=HR_DynamicSelector.lockRows('IdentityEmployee',new Map<String,Object>{'employee'=>employeeId});
        if(staff.size()!=1 || ((HR_Employee__c)staff[0]).HR_User__c!=expectedUser){throw denied;}
        List<SObject> login=HR_DynamicSelector.executeQuery('IdentityLogin',new Map<String,Object>{'login'=>replacement,'yes'=>true});
        if(login.size()!=1 || !HR_DynamicSelector.executeQuery('MyEmployee',new Map<String,Object>{'actor'=>replacement}).isEmpty()){throw denied;}
        Map<String,Object> args=new Map<String,Object>{'employee'=>employeeId};
        if(!HR_DynamicSelector.executeQuery('IdentityPayroll',args).isEmpty() || !HR_DynamicSelector.executeQuery('IdentityDispatches',args).isEmpty() || !HR_DynamicSelector.executeQuery('IdentityFiles',new Map<String,Object>{'employeeKey'=>String.valueOf(employeeId)}).isEmpty()){throw denied;}
        rebinding=employeeId;oldLogin=expectedUser;newLogin=replacement;
        try{HR_Operations.save(new HR_Employee__c(Id=employeeId,HR_User__c=replacement),System.Label.HR_EMP_ERR_IDENTITY_CHANGE);}finally{rebinding=null;oldLogin=null;newLogin=null;}
    }
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation) context.get('operation'), (List<SObject>) context.get('newRows'), (List<SObject>) context.get('oldRows'));
    }

    public void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows) {
        if(operation==System.TriggerOperation.BEFORE_INSERT){for(SObject row:newRows){HR_Employee__c employee=(HR_Employee__c)row;employee.HR_User_Binding_Key__c=employee.HR_User__c==null?null:String.valueOf(employee.HR_User__c);HR_PinService.protectEmployee(employee,null);HR_EmployeeFiles.protectPhoto(employee,null);}return;}
        if (operation==System.TriggerOperation.BEFORE_UPDATE) {
            Map<Id,SObject> previousRows=new Map<Id,SObject>(oldRows);
            HR_OffboardingService.protectExits(newRows,previousRows);
            for (SObject entry : newRows) { HR_Employee__c employee=(HR_Employee__c)entry;Id previousUser=((HR_Employee__c)previousRows.get(employee.Id)).HR_User__c;
                HR_PinService.protectEmployee(employee,(HR_Employee__c)previousRows.get(employee.Id));
                HR_EmployeeFiles.protectPhoto(employee,(HR_Employee__c)previousRows.get(employee.Id));
                employee.HR_User_Binding_Key__c=employee.HR_User__c==null?null:String.valueOf(employee.HR_User__c);
                if(previousUser!=null && previousUser!=employee.HR_User__c && !(employee.Id==rebinding && previousUser==oldLogin && employee.HR_User__c==newLogin)){employee.addError(System.Label.HR_EMP_ERR_IDENTITY_CHANGE);}
            }
            return;
        }
        Map<System.TriggerOperation,String> actions = new Map<System.TriggerOperation,String>{
            System.TriggerOperation.AFTER_INSERT => 'AuditCreate', System.TriggerOperation.AFTER_UPDATE => 'AuditUpdate',
            System.TriggerOperation.AFTER_DELETE => 'AuditDelete'
        };
        if (!actions.containsKey(operation)) {
            throw HR_Exception.invalidConfig();
        }
        Boolean deleting = operation == System.TriggerOperation.AFTER_DELETE;
        Boolean updating = operation == System.TriggerOperation.AFTER_UPDATE;
        Map<Id,SObject> previous = updating ? new Map<Id,SObject>(oldRows) : new Map<Id,SObject>();
        List<SObject> rows = deleting ? oldRows : newRows;
        List<Schema.SObjectField> tracked = new List<Schema.SObjectField>{HR_Employee__c.HR_Status__c,
            HR_Employee__c.HR_Current_Salary__c, HR_Employee__c.HR_Bank_Account__c,HR_Employee__c.HR_User__c,HR_Employee__c.HR_Manager__c};
        List<SObject> evidence = new List<SObject>();
        List<HR_Salary_History__c> history = new List<HR_Salary_History__c>();
        String action = HR_ConfigService.getText(actions.get(operation));
        String reason = updating ? HR_ConfigService.getText('SalaryReason') : null;
        String objectName = HR_Employee__c.SObjectType.getDescribe().getName();
        Datetime timestamp = System.now();
        for (SObject entry : rows) {
            HR_Employee__c employee = (HR_Employee__c) entry;
            HR_Employee__c before = (HR_Employee__c) previous.get(employee.Id);
            List<String> changed = HR_AuditService.changedFields(before, employee, tracked);
            if (updating && changed.isEmpty()) {
                continue;
            }
            evidence.add(new HR_Audit_Log__c(HR_Object_Name__c = objectName, HR_Record_Id__c = String.valueOf(employee.Id),
                HR_Action__c = action, HR_Field_Changes_JSON__c = JSON.serialize(changed),
                HR_Executed_By__c = UserInfo.getUserId(), HR_Timestamp__c = timestamp));
            if (updating && before.HR_Current_Salary__c != employee.HR_Current_Salary__c && !HR_ContractApprovalService.finalizing(employee.Id)) {
                history.add(new HR_Salary_History__c(HR_Employee__c = employee.Id, HR_Previous_Salary__c = before.HR_Current_Salary__c,
                    HR_New_Salary__c = employee.HR_Current_Salary__c, HR_Effective_Date__c = timestamp.date(), HR_Reason__c = reason));
            }
        }
        HR_AuditService.append(evidence);
        if (!history.isEmpty()) {
            List<Database.SaveResult> results = Database.insert(history, false, AccessLevel.USER_MODE);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) {
                    throw new HR_Exception(System.Label.HR_EMP_ERR_HISTORY);
                }
            }
        }
    }
}