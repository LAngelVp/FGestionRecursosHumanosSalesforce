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
        String country=HR_VacationRuleService.accrualCountry();String active=HR_ConfigService.getText('ActiveEmployee');Set<Id> branches=new Set<Id>();
        for(SObject item:staff){Id branch=((HR_Employee__c)item).HR_Branch__c;if(branch!=null){branches.add(branch);}}
        Map<Id,String> sites=new Map<Id,String>();Set<String> countries=new Set<String>{country};
        if(!branches.isEmpty()){for(SObject item:HR_DynamicSelector.executeQuery('PolicySites',new Map<String,Object>{'ids'=>branches})){String code=((HR_Branch__c)item).HR_Country__c;sites.put(item.Id,String.isBlank(code)?country:HR_PolicyService.country(code));}if(sites.size()!=branches.size()){throw HR_Exception.invalidConfig();}countries.addAll(sites.values());}
        Map<String,List<HR_Vacation_Policy_Rule__c>> policies=HR_VacationRuleService.bands(countries);
        Map<String,HR_Vacation_Balance__c> pending = new Map<String,HR_Vacation_Balance__c>();
        for (SObject item : staff) {
            HR_Employee__c employee = (HR_Employee__c) item; Date hire = employee.HR_Hire_Date__c;
            if (hire == null || employee.HR_Status__c != active || hire >= day) { continue; }
            Integer years = day.year() - hire.year();
            if (hire.addYears(years) != day) { continue; }
            Decimal days=HR_VacationService.entitlement(policies.get(employee.HR_Branch__c==null?country:sites.get(employee.HR_Branch__c)),years);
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