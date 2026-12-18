public with sharing class HR_AuditService {
    @TestVisible private static Schema.SObjectType testTarget;
    private static Boolean appending = false;
    public static Boolean isAppending { get { return appending; } }

    public static List<String> changedFields(SObject previous, SObject current, List<Schema.SObjectField> tracked) {
        if (current == null || tracked == null || (previous != null && previous.getSObjectType() != current.getSObjectType())) {
            throw new HR_Exception(System.Label.HR_AUD_ERR_APPEND);
        }
        List<String> names = new List<String>();
        for (Schema.SObjectField field : tracked) {
            Object oldValue = previous == null ? null : previous.get(field);
            if (!JSON.serialize(oldValue).equals(JSON.serialize(current.get(field)))) {
                names.add(field.getDescribe().getName());
            }
        }
        return names;
    }

    public static void append(List<SObject> evidence) {
        if (evidence == null || appending) {
            throw new HR_Exception(System.Label.HR_AUD_ERR_APPEND);
        }
        if (evidence.isEmpty()) {
            return;
        }
        Schema.SObjectType target = testTarget == null ? Schema.getGlobalDescribe().get(HR_ConfigService.getText('AuditTarget')) : testTarget;
        for (SObject entry : evidence) {
            if (entry == null || entry.Id != null || entry.getSObjectType() != target) {
                throw new HR_Exception(System.Label.HR_AUD_ERR_APPEND);
            }
        }
        Savepoint checkpoint = Database.setSavepoint();
        appending = true;
        try {
            List<Database.SaveResult> results = Database.insert(evidence, false, AccessLevel.USER_MODE);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) {
                    throw new HR_Exception(System.Label.HR_AUD_ERR_APPEND);
                }
            }
        } catch (Exception failure) {
            Database.rollback(checkpoint);
            throw new HR_Exception(System.Label.HR_AUD_ERR_APPEND);
        } finally {
            appending = false;
            Database.releaseSavepoint(checkpoint);
        }
    }
}