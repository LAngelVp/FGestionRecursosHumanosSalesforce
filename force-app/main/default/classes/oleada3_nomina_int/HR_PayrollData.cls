public with sharing class HR_PayrollData {
    public static Boolean finalized(String stage) { return stage==text('PayCalculated') || stage==text('PayClosed'); }
    public static String text(String key) { return HR_ConfigService.getText(key); }
    public static Integer amount(String key) {
        HR_System_Config__mdt item = HR_System_Config__mdt.getInstance(key);
        if (item == null || !item.Is_Active__c) { throw HR_Exception.invalidConfig(); }
        return HR_ConfigService.queryLimit(item.Numeric_Value__c);
    }
    public static void authorize() {
        if (!FeatureManagement.checkPermission('HR_Run_Payroll')) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); }
    }
    public static List<SObject> window(String plan, Map<String,Object> bindings) {
        List<SObject> rows = HR_DynamicSelector.executeQuery(plan,bindings);
        if (rows.size() >= HR_Query_Config__mdt.getInstance(plan).Query_Limit__c) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); }
        return rows;
    }
    public static HR_Payroll_Period__c period(Id recordId, Boolean locked) {
        Map<String,Object> bindings = new Map<String,Object>{'periodId' => recordId};
        List<SObject> rows = locked ? HR_DynamicSelector.lockRows('PayrollPeriod',bindings) : HR_DynamicSelector.executeQuery('PayrollPeriod',bindings);
        if (rows.isEmpty()) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); } return (HR_Payroll_Period__c) rows[0];
    }
    public static HR_Payroll_Receipt__c receipt(Id recordId, Boolean locked) {
        Map<String,Object> bindings = new Map<String,Object>{'receiptId' => recordId};
        List<SObject> rows = locked ? HR_DynamicSelector.lockRows('ReceiptById',bindings) : HR_DynamicSelector.executeQuery('ReceiptById',bindings);
        if (rows.isEmpty()) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); } return (HR_Payroll_Receipt__c) rows[0];
    }
    public static void write(List<SObject> rows, Boolean inserting) {
        if (rows.isEmpty()) { return; }
        List<Database.SaveResult> results = inserting ? Database.insert(rows,false,AccessLevel.USER_MODE) : Database.update(rows,false,AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) { if (!result.isSuccess()) { throw new HR_Exception(System.Label.HR_NOM_ERR_RUN); } }
    }
    public static void evidence(SObject entry, String action) {
        HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=entry.getSObjectType().getDescribe().getName(),
            HR_Record_Id__c=String.valueOf(entry.Id), HR_Action__c=text(action), HR_Timestamp__c=System.now(), HR_Executed_By__c=UserInfo.getUserId())});
    }
}