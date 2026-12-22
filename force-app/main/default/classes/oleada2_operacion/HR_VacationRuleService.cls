public with sharing class HR_VacationRuleService implements HR_ITriggerHandler {
    private static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_CORE_ERR_BAND);}
    public static String primary(){return HR_ConfigService.getText('CoreCountry');}
    public static String accrualCountry(){String nation=primary();return HR_PolicyService.policy('CoreModules',nation).Id==null?HR_ConfigService.getText('AnnualCountry'):nation;}
    @AuraEnabled(cacheable=true) public static List<SObject> rules(String country){
        HR_PolicyService.authorize();return HR_ServiceRequestService.window('CoreRules',new Map<String,Object>{'country'=>HR_PolicyService.country(country)});
    }
    @AuraEnabled public static void saveRules(String country,List<HR_Vacation_Policy_Rule__c> changes){
        HR_PolicyService.authorize();String nation=HR_PolicyService.country(country);if(changes==null || changes.isEmpty()){throw invalid();}
        Map<Id,SObject> allowed=new Map<Id,SObject>(rules(nation));List<SObject> inserts=new List<SObject>(),updates=new List<SObject>();
        for(HR_Vacation_Policy_Rule__c change:changes){if(change==null || (change.Id!=null&&!allowed.containsKey(change.Id))){throw invalid();}
            HR_Vacation_Policy_Rule__c rule=new HR_Vacation_Policy_Rule__c(Id=change.Id,HR_Country_Code__c=nation,HR_Min_Years__c=change.HR_Min_Years__c,HR_Max_Years__c=change.HR_Max_Years__c,HR_Entitled_Days__c=change.HR_Entitled_Days__c,HR_Is_Active__c=change.HR_Is_Active__c==true);
            if(rule.Id==null){inserts.add(rule);}else{updates.add(rule);}}
        Savepoint checkpoint=Database.setSavepoint();try{
            if(HR_PolicyService.policy('PolicyTimes',nation).Id==null){HR_PolicyService.savePolicy(nation,HR_PolicyService.defaults(nation));}
            HR_Operations.saveAll(updates,System.Label.HR_CORE_ERR_BAND);HR_Operations.saveAll(inserts,System.Label.HR_CORE_ERR_BAND);
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
    }
    @AuraEnabled public static void removeRule(String country,Id ruleId){
        if(!new Map<Id,SObject>(rules(country)).containsKey(ruleId)){throw invalid();}
        for(Database.DeleteResult result:Database.delete(new List<HR_Vacation_Policy_Rule__c>{new HR_Vacation_Policy_Rule__c(Id=ruleId)},false,AccessLevel.USER_MODE)){if(!result.isSuccess()){throw invalid();}}
    }
    public static Map<String,List<HR_Vacation_Policy_Rule__c>> bands(Set<String> countries){
        Map<String,List<HR_Vacation_Policy_Rule__c>> result=new Map<String,List<HR_Vacation_Policy_Rule__c>>();Set<String> missing=countries.clone();
        for(SObject item:HR_ServiceRequestService.window('CoreBands',new Map<String,Object>{'countries'=>countries,'active'=>true})){
            HR_Vacation_Policy_Rule__c rule=(HR_Vacation_Policy_Rule__c)item;add(result,rule);missing.remove(rule.HR_Country_Code__c);
        }
        for(HR_Vacation_Policy__mdt item:HR_Vacation_Policy__mdt.getAll().values()){if(item.Is_Active__c && missing.contains(item.Country_Code__c)){add(result,fromMetadata(item));}}
        return result;
    }
    public static HR_Vacation_Policy_Rule__c fromMetadata(HR_Vacation_Policy__mdt item){return new HR_Vacation_Policy_Rule__c(HR_Country_Code__c=item.Country_Code__c,HR_Min_Years__c=item.Min_Years__c,HR_Max_Years__c=item.Max_Years__c,HR_Entitled_Days__c=item.Entitled_Days__c,HR_Is_Active__c=true);}
    private static void add(Map<String,List<HR_Vacation_Policy_Rule__c>> groups,HR_Vacation_Policy_Rule__c rule){String country=rule.HR_Country_Code__c;if(!groups.containsKey(country)){groups.put(country,new List<HR_Vacation_Policy_Rule__c>());}groups.get(country).add(rule);}
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation operation,List<SObject> rows,List<SObject> oldRows){
        if(!HR_InstallHandler.initializing){HR_PolicyService.authorize();}Set<String> countries=new Set<String>();Set<Id> edited=oldRows==null?new Set<Id>():new Map<Id,SObject>(oldRows).keySet();
        if(oldRows!=null){for(SObject old:oldRows){countries.add(((HR_Vacation_Policy_Rule__c)old).HR_Country_Code__c);}}
        if(rows!=null){for(SObject item:rows){HR_Vacation_Policy_Rule__c rule=(HR_Vacation_Policy_Rule__c)item;
            if(String.isBlank(rule.HR_Country_Code__c) || rule.HR_Min_Years__c==null || rule.HR_Min_Years__c<0 || rule.HR_Max_Years__c==null || rule.HR_Max_Years__c<rule.HR_Min_Years__c || rule.HR_Entitled_Days__c==null || rule.HR_Entitled_Days__c<=0){throw invalid();}
            rule.HR_Country_Code__c=HR_PolicyService.country(rule.HR_Country_Code__c);rule.HR_Key__c=rule.HR_Country_Code__c+':'+String.valueOf(rule.HR_Min_Years__c.intValue());countries.add(rule.HR_Country_Code__c);
        }}
        Set<String> keys=new Set<String>();for(String nation:countries){keys.add(HR_PolicyService.key(nation));}
        if(HR_DynamicSelector.lockRows('CoreBandLocks',new Map<String,Object>{'keys'=>keys}).size()!=countries.size()){throw invalid();}
        if(operation==System.TriggerOperation.BEFORE_DELETE){return;}
        Map<String,List<HR_Vacation_Policy_Rule__c>> groups=new Map<String,List<HR_Vacation_Policy_Rule__c>>();
        for(SObject item:HR_ServiceRequestService.window('CoreBands',new Map<String,Object>{'countries'=>countries,'active'=>true})){if(!edited.contains(item.Id)){add(groups,(HR_Vacation_Policy_Rule__c)item);}}
        for(SObject item:rows){HR_Vacation_Policy_Rule__c rule=(HR_Vacation_Policy_Rule__c)item;if(!rule.HR_Is_Active__c){continue;}
            if(groups.containsKey(rule.HR_Country_Code__c)){for(HR_Vacation_Policy_Rule__c peer:groups.get(rule.HR_Country_Code__c)){if(rule.HR_Min_Years__c<=peer.HR_Max_Years__c && peer.HR_Min_Years__c<=rule.HR_Max_Years__c){throw invalid();}}}add(groups,rule);
        }
    }
}