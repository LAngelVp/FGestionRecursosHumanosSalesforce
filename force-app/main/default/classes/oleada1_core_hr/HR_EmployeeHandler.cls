public with sharing class HR_EmployeeHandler implements HR_ITriggerHandler {
    public void execute(Map<String,Object> context) {
        handle((System.TriggerOperation) context.get('operation'), (List<SObject>) context.get('newRows'), (List<SObject>) context.get('oldRows'));
    }

    public void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows) {
        if(operation==System.TriggerOperation.BEFORE_INSERT){for(SObject row:newRows){HR_PinService.protectEmployee((HR_Employee__c)row,null);HR_EmployeeFiles.protectPhoto((HR_Employee__c)row,null);}return;}
        if (operation==System.TriggerOperation.BEFORE_UPDATE) {
            Map<Id,SObject> previousRows=new Map<Id,SObject>(oldRows);
            HR_OffboardingService.protectExits(newRows,previousRows);
            for (SObject entry : newRows) { HR_Employee__c employee=(HR_Employee__c)entry;Id previousUser=((HR_Employee__c)previousRows.get(employee.Id)).HR_User__c;
                HR_PinService.protectEmployee(employee,(HR_Employee__c)previousRows.get(employee.Id));
                HR_EmployeeFiles.protectPhoto(employee,(HR_Employee__c)previousRows.get(employee.Id));
                if(previousUser!=null && previousUser!=employee.HR_User__c){employee.addError(System.Label.HR_EMP_ERR_IDENTITY_CHANGE);}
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
            HR_Employee__c.HR_Current_Salary__c, HR_Employee__c.HR_Bank_Account__c};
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