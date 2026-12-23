public with sharing class HR_Operations {
    @AuraEnabled(cacheable=true) public static List<Map<String,Object>> myPayslips() {
        Id employee=identity().Id; List<Map<String,Object>> result=new List<Map<String,Object>>();
        List<SObject> files=HR_DynamicSelector.executeQuery('EnterprisePayslips',new Map<String,Object>{'employeeKey'=>String.valueOf(employee),'latest'=>true});
        String path=HR_ConfigService.getText('PdfDownloadPath');
        for (SObject item : files) { ContentVersion version=(ContentVersion)item; result.add(new Map<String,Object>{'Id'=>version.Id,'title'=>version.Title,'date'=>version.CreatedDate,'url'=>path+version.Id}); }
        return result;
    }
    private static Schema.SObjectType writeTarget;
    @TestVisible private static StatusCode lastFailureCode;

    public static Boolean isWriting(Schema.SObjectType target) { return writeTarget == target; }

    @AuraEnabled(cacheable=true)
    public static HR_Employee__c identity() {
        List<SObject> rows = HR_DynamicSelector.executeQuery('MyEmployee', new Map<String,Object>{'actor' => UserInfo.getUserId()});
        return singleIdentity(rows);
    }
    @TestVisible private static HR_Employee__c singleIdentity(List<SObject> rows){
        if (rows.isEmpty() || rows.size() != 1) { throw problem(System.Label.HR_GEN_ERR_IDENTITY); }
        return (HR_Employee__c) rows[0];
    }

    public static AuraHandledException problem(String label) {
        AuraHandledException failure = new AuraHandledException(label);
        failure.setMessage(label);
        return failure;
    }

    public static String key(Id employee, Object period) { return String.valueOf(employee) + ':' + String.valueOf(period); }

    public static void save(SObject record, String errorLabel) {
        saveAll(new List<SObject>{record},errorLabel);
    }
    public static void saveAll(List<SObject> rows,String errorLabel){
        if(rows.isEmpty()){return;}SObject record=rows[0];for(SObject item:rows){if(item.getSObjectType()!=record.getSObjectType() || (record.Id==null)!=(item.Id==null)){throw HR_Exception.invalidConfig();}}
        Schema.SObjectType previous = writeTarget;
        writeTarget = record.getSObjectType();
        try {
            List<Database.SaveResult> results = record.Id == null ? Database.insert(rows, false, AccessLevel.USER_MODE)
                : Database.update(rows, false, AccessLevel.USER_MODE);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) {
                    for(Database.Error issue : result.getErrors()) { lastFailureCode=issue.getStatusCode();if(lastFailureCode==StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION) { throw problem(issue.getMessage()); } }
                    throw problem(errorLabel);
                }
            }
        } finally { writeTarget = previous; }
    }
}