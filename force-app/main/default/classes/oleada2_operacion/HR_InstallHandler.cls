global with sharing class HR_InstallHandler implements InstallHandler {
    public static Boolean initializing {get;private set;}
    static {initializing=false;}
    global void onInstall(InstallContext context){
        if(context==null || context.previousVersion()!=null){return;}
        initializing=true;try{initialize(context.installerId());}finally{initializing=false;}
    }
    public static Boolean initialize(Id owner){
        if(!initializing){HR_PolicyService.authorize();owner=UserInfo.getUserId();}
        String country=HR_VacationRuleService.primary();Boolean changed=false;
        if(HR_PolicyService.policy('CoreModules',country).Id==null){HR_Policy_Config__c policy=HR_PolicyService.defaults(country);
            policy.HR_Enable_Attendance_Module__c=false;policy.HR_Enable_Payroll_Module__c=false;if(owner!=null){policy.OwnerId=owner;}
            HR_Operations.save(policy,System.Label.HR_CORE_ERR_DATA);changed=true;}
        if(!HR_DynamicSelector.executeQuery('CoreRules',new Map<String,Object>{'country'=>country}).isEmpty()){return changed;}
        List<SObject> rows=new List<SObject>();for(HR_Vacation_Policy__mdt item:HR_Vacation_Policy__mdt.getAll().values()){
            if(item.Is_Active__c && item.Country_Code__c==country){HR_Vacation_Policy_Rule__c rule=HR_VacationRuleService.fromMetadata(item);if(owner!=null){rule.OwnerId=owner;}rows.add(rule);}}
        if(rows.isEmpty()){throw HR_Exception.invalidConfig();}HR_Operations.saveAll(rows,System.Label.HR_CORE_ERR_BAND);return true;
    }
}