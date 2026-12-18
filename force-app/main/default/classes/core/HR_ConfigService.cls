public with sharing class HR_ConfigService {
    private static HR_System_Config__mdt active(String key) {
        HR_System_Config__mdt entry = String.isBlank(key) ? null : HR_System_Config__mdt.getInstance(key);
        if (entry == null || entry.Is_Active__c != true) {
            throw HR_Exception.invalidConfig();
        }
        return entry;
    }

    public static String getText(String key) {
        String value = active(key).Config_Value__c;
        if (String.isBlank(value)) {
            throw HR_Exception.invalidConfig();
        }
        return value;
    }

    public static Integer getDefaultQueryLimit() {
        return queryLimit(active('DefaultQueryLimit').Numeric_Value__c);
    }

    public static Integer queryLimit(Decimal value) {
        if (value == null || value <= 0 || value > Limits.getLimitQueryRows() || value != value.round()) {
            throw HR_Exception.invalidConfig();
        }
        return value.intValue();
    }
}