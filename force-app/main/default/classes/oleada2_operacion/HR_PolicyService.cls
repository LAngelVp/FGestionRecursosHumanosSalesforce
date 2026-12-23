public with sharing class HR_PolicyService implements HR_ITriggerHandler {
    private static Map<String,Map<String,Object>> configs=new Map<String,Map<String,Object>>();
    private static Map<String,HR_Policy_Config__c> cache=new Map<String,HR_Policy_Config__c>();
    public static Map<String,Object> settings(String key){
        if(!configs.containsKey(key)){configs.put(key,(Map<String,Object>)JSON.deserializeUntyped(HR_ConfigService.getText(key)));}return configs.get(key);
    }
    public static String token(String name){return (String)settings('PolicyTokens').get(name);}
    public static String stage(String name){return (String)settings('ApprovalTokens').get(name);}
    public static String country(String value){String result=String.isBlank(value)?HR_ConfigService.getText('AnnualCountry'):value.trim().toUpperCase();if(!Pattern.matches('[A-Z]{2,5}',result)){throw invalid();}return result;}
    private static AuraHandledException invalid(){return HR_Operations.problem(System.Label.HR_ORG_ERR_POLICY);}
    public static String key(String nation){return String.valueOf(UserInfo.getOrganizationId())+':'+country(nation);}
    public static HR_Policy_Config__c defaults(String nation){
        Map<String,Object> cfg=settings('PolicyDefaults');return new HR_Policy_Config__c(HR_Key__c=key(nation),HR_Country__c=country(nation),HR_Tolerance_Minutes__c=(Integer)cfg.get('tolerance'),HR_Absence_Cutoff_Minutes__c=(Integer)cfg.get('cutoff'),HR_Max_Lunch_Minutes__c=(Integer)cfg.get('lunch'),HR_Tardies_Per_Absence__c=(Integer)cfg.get('tardies'),HR_Absence_Penalty_Type__c=(String)cfg.get('type'),HR_Absence_Penalty_Value__c=(Integer)cfg.get('penalty'),HR_Department_Stage__c=(Boolean)cfg.get('manager'),HR_HR_Stage__c=(Boolean)cfg.get('hr'),HR_Director_Stage__c=(Boolean)cfg.get('director'),HR_Notify_Internal__c=(Boolean)cfg.get('internal'),HR_Notify_Email__c=(Boolean)cfg.get('email'),HR_Geo_Enabled__c=HR_System_Config__mdt.getInstance('GeoEnabled').Boolean_Value__c,HR_Max_Pin_Failures__c=HR_PayrollData.amount('PinMaxFailures'));
    }
    public static Map<String,HR_Policy_Config__c> policies(String plan,Set<String> nations){
        Map<String,HR_Policy_Config__c> result=new Map<String,HR_Policy_Config__c>();Set<String> keys=new Set<String>();String prefix=String.valueOf(UserInfo.getUserId())+':'+plan+':';
        for(String nation:nations){String code=country(nation);String lookup=key(code);if(!cache.containsKey(prefix+lookup)){keys.add(lookup);}result.put(code,null);}
        if(!keys.isEmpty()){for(SObject item:HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'keys'=>keys})){HR_Policy_Config__c row=(HR_Policy_Config__c)item;cache.put(prefix+row.HR_Key__c,row);}for(String lookup:keys){if(!cache.containsKey(prefix+lookup)){cache.put(prefix+lookup,defaults(lookup.substringAfter(':')));}}}
        for(String code:result.keySet()){result.put(code,cache.get(prefix+key(code)));}return result;
    }
    public static HR_Policy_Config__c policy(String plan,String nation){String code=country(nation);return policies(plan,new Set<String>{code}).get(code);}
    public static Map<Id,String> sites(Set<Id> ids){Map<Id,String> result=new Map<Id,String>();if(!ids.isEmpty()){for(SObject row:HR_DynamicSelector.executeQuery('PolicySites',new Map<String,Object>{'ids'=>ids})){result.put(row.Id,country(((HR_Branch__c)row).HR_Country__c));}if(result.size()!=ids.size()){throw invalid();}}return result;}
    public static String siteCountry(Id branch){return branch==null?country(null):sites(new Set<Id>{branch}).get(branch);}
    @AuraEnabled(cacheable=true) public static String validationCountry(Id branchId){return branchId==null?HR_VacationRuleService.primary():siteCountry(branchId);}
    public static void authorize(){if(!FeatureManagement.checkPermission('HR_Manage_Enterprise')){throw invalid();}}
    @AuraEnabled public static List<SObject> acknowledgements(Id policyId,Id employeeId){
        HR_CompanyPolicyService.published(policyId);
        Set<Id> allowed=new Set<Id>();
        if(FeatureManagement.checkPermission('HR_Manage_Enterprise')){
            allowed.addAll(new Map<Id,SObject>(HR_ServiceRequestService.employees()).keySet());
        }else{
            List<SObject> team=HR_VacationService.beneficiaries();
            allowed.addAll(new Map<Id,SObject>(team).keySet());
            if(FeatureManagement.checkPermission('HR_Delegate_Leave')){allowed.remove(HR_Operations.identity().Id);}
        }
        if(employeeId!=null){allowed.retainAll(new Set<Id>{employeeId});}
        if(allowed.isEmpty()){return new List<SObject>();}
        return HR_ServiceRequestService.window('CoreAcks',new Map<String,Object>{'entry'=>policyId,'ids'=>allowed});
    }
    public static Id verifiedSenderId(String address){
        if(String.isBlank(address)||!OrgWideEmailAddress.SObjectType.getDescribe().isAccessible()){return null;}
        try{
            List<SObject> matches=HR_DynamicSelector.executeQuery('CoreVerifiedSender',new Map<String,Object>{'address'=>address.trim(),'verified'=>true});
            return senderMatch(address,matches);
        }catch(HR_Exception unavailable){return null;}
    }
    @TestVisible private static Id senderMatch(String address,List<SObject> matches){
        if(matches.size()!=1){return null;}
        OrgWideEmailAddress sender=(OrgWideEmailAddress)matches[0];
        return sender.IsVerified && address.trim().equalsIgnoreCase(sender.Address)?sender.Id:null;
    }
    @AuraEnabled(cacheable=true) public static Boolean hasVerifiedSender(String nation){
        authorize();return verifiedSenderId(policy('F8Brand',nation).HR_Sender_Email__c)!=null;
    }
    @AuraEnabled(cacheable=true) public static Map<String,Boolean> moduleFlags(){
        HR_Policy_Config__c row=policy('CoreModules',HR_VacationRuleService.primary());
        return new Map<String,Boolean>{'attendance'=>row.HR_Enable_Attendance_Module__c==true && FeatureManagement.checkPermission('HR_Use_Attendance_Module'),
            'payroll'=>row.HR_Enable_Payroll_Module__c==true && FeatureManagement.checkPermission('HR_Use_Payroll_Module')};
    }
    @AuraEnabled(cacheable=true) public static HR_Policy_Config__c load(String nation){
        authorize();HR_Policy_Config__c result=defaults(nation);List<HR_Policy_Config__c> parts=new List<HR_Policy_Config__c>{policy('PolicyTimes',nation),policy('PolicyPay',nation),policy('PolicyFlow',nation),policy('F8Brand',nation),policy('F8Terms',nation),policy('CoreModules',nation)};for(HR_Policy_Config__c part:parts){for(String name:part.getPopulatedFieldsAsMap().keySet()){if(name!='CreatedDate'){result.put(name,part.get(name));}}}if(result.HR_Expiry_Days__c==null){result.HR_Expiry_Days__c=(String)HR_CommercialPayroll.defaults().get('expiry');}if(result.HR_Overtime_Factor__c==null){result.HR_Overtime_Factor__c=(Integer)HR_CommercialPayroll.defaults().get('extraFactor');}return result;
    }
    @AuraEnabled public static Id savePolicy(String nation,HR_Policy_Config__c values){
        authorize();if(values==null){throw invalid();}HR_Policy_Config__c prior=policy('PolicyTimes',nation);HR_Policy_Config__c row=values.clone(false,false,false,false);if(prior.Id==null){row=defaults(nation);for(String field:values.getPopulatedFieldsAsMap().keySet()){if(field!='Id'){row.put(field,values.get(field));}}}row.Id=prior.Id;row.HR_Country__c=country(nation);row.HR_Key__c=key(nation);HR_Operations.save(row,System.Label.HR_ORG_ERR_POLICY);cache.clear();return row.Id;
    }
    @AuraEnabled(cacheable=true) public static HR_Policy_Config__c loadCommercial(String nation){return load(String.isBlank(nation)?HR_VacationRuleService.primary():nation);}
    public static Boolean ensureBase(){authorize();if(policy('PolicyTimes',null).Id!=null){return false;}savePolicy(null,defaults(null));return true;}
    public static Boolean enabled(HR_Policy_Config__c row){return row.HR_Department_Stage__c || row.HR_HR_Stage__c || row.HR_Director_Stage__c;}
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation op,List<SObject> rows,List<SObject> oldRows){
        cache.clear();Map<Id,SObject> previous=oldRows==null?new Map<Id,SObject>():new Map<Id,SObject>(oldRows);List<SObject> evidence=new List<SObject>();
        for(SObject item:rows){HR_Policy_Config__c row=(HR_Policy_Config__c)item;
            if(op==System.TriggerOperation.BEFORE_INSERT || op==System.TriggerOperation.BEFORE_UPDATE){
                try{HR_ContractExpiryBatch.thresholds(row.HR_Expiry_Days__c);}catch(AuraHandledException invalidDays){row.addError(System.Label.HR_EMP_ERR_EXPIRY);}if(row.HR_Overtime_Factor__c!=null && row.HR_Overtime_Factor__c<=0){row.addError(System.Label.HR_ORG_ERR_POLICY);}
                Boolean installing=op==System.TriggerOperation.BEFORE_INSERT && HR_InstallHandler.initializing;
                if((!installing && !FeatureManagement.checkPermission('HR_Manage_Enterprise')) || row.HR_Country__c==null || !Pattern.matches('[A-Z]{2,5}',row.HR_Country__c) || row.HR_Key__c!=key(row.HR_Country__c) || (previous.containsKey(row.Id) && row.HR_Key__c!=((HR_Policy_Config__c)previous.get(row.Id)).HR_Key__c) || row.HR_Tolerance_Minutes__c==null || row.HR_Tolerance_Minutes__c<0 || row.HR_Absence_Cutoff_Minutes__c==null || row.HR_Absence_Cutoff_Minutes__c<=row.HR_Tolerance_Minutes__c || row.HR_Absence_Cutoff_Minutes__c>=1440 || row.HR_Max_Lunch_Minutes__c==null || row.HR_Max_Lunch_Minutes__c<=0 || row.HR_Max_Lunch_Minutes__c>=1440 || row.HR_Tardies_Per_Absence__c==null || row.HR_Tardies_Per_Absence__c<1 || row.HR_Absence_Penalty_Value__c==null || row.HR_Absence_Penalty_Value__c<0 || String.isBlank(row.HR_Absence_Penalty_Type__c) || (row.HR_Absence_Penalty_Type__c!=token('fixed') && row.HR_Absence_Penalty_Value__c>100) || row.HR_Max_Pin_Failures__c==null || row.HR_Max_Pin_Failures__c<1 || row.HR_Max_Pin_Failures__c>HR_Query_Config__mdt.getInstance('KioskDenials').Query_Limit__c || (row.HR_HR_Stage__c && row.HR_HR_User__c==null) || (row.HR_Director_Stage__c && row.HR_Director_User__c==null)){row.addError(System.Label.HR_ORG_ERR_POLICY);}
            }else{evidence.add(new HR_Audit_Log__c(HR_Object_Name__c=row.getSObjectType().getDescribe().getName(),HR_Record_Id__c=String.valueOf(row.Id),HR_Action__c=HR_ConfigService.getText(oldRows==null?'AuditCreate':'AuditUpdate'),HR_Timestamp__c=System.now(),HR_Executed_By__c=UserInfo.getUserId()));}
        }HR_AuditService.append(evidence);
    }
}