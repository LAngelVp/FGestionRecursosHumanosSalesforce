public with sharing class HR_Operations {
    private static Schema.SObjectType writeTarget;

    public static Boolean isWriting(Schema.SObjectType target) { return writeTarget == target; }

    @AuraEnabled(cacheable=true)
    public static HR_Employee__c identity() {
        List<SObject> rows = HR_DynamicSelector.executeQuery('MyEmployee', new Map<String,Object>{'actor' => UserInfo.getUserId()});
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
        Schema.SObjectType previous = writeTarget;
        writeTarget = record.getSObjectType();
        try {
            List<SObject> rows = new List<SObject>{record};
            List<Database.SaveResult> results = record.Id == null ? Database.insert(rows, false, AccessLevel.USER_MODE)
                : Database.update(rows, false, AccessLevel.USER_MODE);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) { throw problem(errorLabel); }
            }
        } finally { writeTarget = previous; }
    }
}