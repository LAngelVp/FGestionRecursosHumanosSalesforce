public with sharing class HR_AccrualService {
    @InvocableMethod
    public static void anniversaries(List<Id> employeeIds) { accrue(new Set<Id>(employeeIds), Date.today()); }

    @TestVisible private static void accrue(Set<Id> ids, Date day) {
        if (ids.isEmpty()) { return; }
        for (String plan : new List<String>{'AnnualEmployees', 'BalancesByKeys'}) {
            HR_Query_Config__mdt entry = HR_Query_Config__mdt.getInstance(plan);
            if (entry == null || entry.Is_Active__c != true || ids.size() > HR_ConfigService.queryLimit(entry.Query_Limit__c)) { throw HR_Exception.invalidConfig(); }
        }
        List<SObject> staff = HR_DynamicSelector.executeQuery('AnnualEmployees', new Map<String,Object>{'ids' => ids});
        if (staff.size() != ids.size()) { throw HR_Exception.invalidConfig(); }
        String country = HR_ConfigService.getText('AnnualCountry'); String active = HR_ConfigService.getText('ActiveEmployee');
        List<HR_Vacation_Policy__mdt> policies = HR_Vacation_Policy__mdt.getAll().values();
        Map<String,HR_Vacation_Balance__c> pending = new Map<String,HR_Vacation_Balance__c>();
        for (SObject item : staff) {
            HR_Employee__c employee = (HR_Employee__c) item; Date hire = employee.HR_Hire_Date__c;
            if (hire == null || employee.HR_Status__c != active || hire >= day) { continue; }
            Integer years = day.year() - hire.year();
            if (hire.addYears(years) != day) { continue; }
            Decimal days;
            for (HR_Vacation_Policy__mdt policy : policies) {
                if (policy.Is_Active__c && policy.Country_Code__c == country && policy.Min_Years__c <= years && policy.Max_Years__c >= years) {
                    if (days != null || policy.Entitled_Days__c == null || policy.Entitled_Days__c <= 0) { throw HR_Exception.invalidConfig(); }
                    days = policy.Entitled_Days__c;
                }
            }
            if (days == null) { throw HR_Exception.invalidConfig(); }
            String key = HR_Operations.key(employee.Id, day.year());
            pending.put(key, new HR_Vacation_Balance__c(HR_Key__c = key, HR_Employee__c = employee.Id, HR_Period_Year__c = day.year(),
                HR_Entitled_Days__c = days, HR_Taken_Days__c = 0, HR_Expiration_Date__c = Date.newInstance(day.year()+1,1,1).addDays(-1)));
        }
        if (pending.isEmpty()) { return; }
        List<SObject> previous = HR_DynamicSelector.executeQuery('BalancesByKeys', new Map<String,Object>{'keys' => pending.keySet()});
        for (SObject entry : previous) { pending.remove(((HR_Vacation_Balance__c) entry).HR_Key__c); }
        if (!pending.isEmpty()) {
            List<Database.SaveResult> results = Database.insert(pending.values(), false, AccessLevel.USER_MODE);
            for (Database.SaveResult result : results) {
                if (!result.isSuccess()) { throw HR_Exception.invalidConfig(); }
            }
        }
    }
}