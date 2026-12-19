public with sharing class HR_ControlCenterService {
    private static void authorize() {
        if (!FeatureManagement.checkPermission('HR_Manage_Enterprise')) { throw HR_Operations.problem(System.Label.HR_ORG_ERR_CENTER); }
    }
    private static Map<String,Object> platform() { return HR_PolicyService.settings('CCPlatform'); }
    private static String platformValue(String key) { return (String)platform().get(key); }
    private static Boolean exists(String plan, Map<String,Object> bindings) { return !HR_DynamicSelector.executeQuery(plan,bindings).isEmpty(); }
    private static String present(String plan, Map<String,Object> bindings) {
        try { return exists(plan,bindings)?'ok':'pending'; } catch (HR_Exception unavailable) { return 'warning'; }
    }
    private static String policyState() {
        try {
            HR_Policy_Config__c policy=HR_PolicyService.policy('PolicyTimes',null);
            if (policy.Id==null) { return 'pending'; }
            return policy.HR_Tolerance_Minutes__c!=null && policy.HR_Tolerance_Minutes__c>=0 && policy.HR_Absence_Cutoff_Minutes__c>policy.HR_Tolerance_Minutes__c && policy.HR_Max_Lunch_Minutes__c>0 && policy.HR_Max_Pin_Failures__c>0?'ok':'warning';
        } catch (HR_Exception unavailable) { return 'warning'; }
    }
    private static String guestState() {
        try {
            List<SObject> guests=HR_PayrollData.window('CCGuests',new Map<String,Object>{'kind'=>platformValue('guest'),'active'=>true});
            return guestAccess(guests);
        } catch(HR_Exception unavailable) { return 'warning'; }
    }
    @TestVisible private static String guestAccess(List<SObject> guests){
        if (guests.isEmpty()) { return 'pending'; }
        Set<Id> users=new Map<Id,SObject>(guests).keySet(),profiles=new Set<Id>();
        for (SObject item:guests) { profiles.add(((User)item).ProfileId); }
        String guestSet=(String)HR_PolicyService.settings('CCRoles').get('guest');
        Set<Id> setIds=new Map<Id,SObject>(HR_DynamicSelector.executeQuery('CCManagedSets',new Map<String,Object>{'names'=>new Set<String>{guestSet},'owned'=>false,'ns'=>null})).keySet();
        if (!setIds.isEmpty() && exists('CCEffectiveGrant',new Map<String,Object>{'users'=>users,'sets'=>setIds,'active'=>true})) { return 'ok'; }
        List<SObject> classes=HR_DynamicSelector.executeQuery('CCClass',new Map<String,Object>{'name'=>platformValue('class'),'ns'=>null});
        if (classes.isEmpty()) { return 'warning'; }
        List<SObject> grants=HR_PayrollData.window('CCClassGrants',new Map<String,Object>{'classId'=>classes[0].Id});
        Set<Id> parents=new Set<Id>();for(SObject item:grants){parents.add(((SetupEntityAccess)item).ParentId);}
        return hasClassGrant(users,profiles,parents)?'ok':'pending';
    }
    @TestVisible private static Boolean hasClassGrant(Set<Id> users,Set<Id> profiles,Set<Id> parents){
        return !parents.isEmpty() && (exists('CCGuestProfiles',new Map<String,Object>{'profiles'=>profiles,'parents'=>parents}) || exists('CCEffectiveGrant',new Map<String,Object>{'users'=>users,'sets'=>parents,'active'=>true}));
    }

    private class Schedule {
        String key,name,cron,title; List<CronTrigger> jobs=new List<CronTrigger>();
        Schedule(String key,String name,String cron,String title){this.key=key;this.name=name;this.cron=cron;this.title=title;}
        CronTrigger current(){return jobs.size()==1?jobs[0]:null;}
        Boolean active(){CronTrigger job=current();return job!=null && platformValue('live').split(',').contains(job.State);}
        String state(){if(jobs.size()>1){return 'warning';}if(!active()){return 'pending';}return current().CronExpression==cron && current().NextFireTime!=null?'ok':'warning';}
        Map<String,Object> dto(){CronTrigger job=current();return new Map<String,Object>{'key'=>key,'label'=>title,'active'=>active(),'state'=>state(),'ambiguous'=>jobs.size()>1,'cron'=>cron,'effectiveCron'=>job?.CronExpression,'next'=>job?.NextFireTime,'zone'=>job?.TimeZoneSidKey};}
    }
    private static Map<String,Schedule> schedules(){
        Schedule close=new Schedule('attendance',HR_ConfigService.getText('CloseJob'),HR_ConfigService.getText('CloseCron'),System.Label.HR_ORG_LBL_CLOSE_JOB);
        Schedule expiry=new Schedule('expiry',(String)HR_CommercialPayroll.defaults().get('job'),(String)HR_CommercialPayroll.defaults().get('cron'),System.Label.HR_ORG_LBL_EXPIRY_JOB);
        if(close.name==expiry.name){throw HR_Operations.problem(System.Label.HR_ORG_ERR_JOB);}
        Map<String,Schedule> byName=new Map<String,Schedule>{close.name=>close,expiry.name=>expiry};Map<Id,Schedule> byDetail=new Map<Id,Schedule>();
        for(SObject item:HR_PayrollData.window('CCJobDetails',new Map<String,Object>{'names'=>byName.keySet(),'kind'=>platformValue('apexJob')})){
            byDetail.put(item.Id,byName.get(((CronJobDetail)item).Name));
        }
        if(!byDetail.isEmpty()){
            Set<String> states=new Set<String>((platformValue('live')+','+platformValue('paused')).split(','));
            for(SObject item:HR_PayrollData.window('CCSchedules',new Map<String,Object>{'ids'=>byDetail.keySet(),'states'=>states})){
                CronTrigger job=(CronTrigger)item;byDetail.get(job.CronJobDetailId).jobs.add(job);
            }
        }
        return new Map<String,Schedule>{close.key=>close,expiry.key=>expiry};
    }
    private static Map<String,Object> pillar(String key,String title,String state){return new Map<String,Object>{'key'=>key,'label'=>title,'state'=>state};}
    @AuraEnabled(cacheable=true) public static Map<String,Object> getSystemHealth(){
        authorize();List<Map<String,Object>> jobs=new List<Map<String,Object>>();String jobState='warning';
        try{Map<String,Schedule> managed=schedules();Schedule close=managed.get('attendance'),expiry=managed.get('expiry');jobs.add(close.dto());jobs.add(expiry.dto());jobState=close.state()=='ok' && expiry.state()=='ok'?'ok':close.jobs.isEmpty() && expiry.jobs.isEmpty()?'pending':'warning';}
        catch(Exception unavailable){jobState='warning';}
        Map<String,Object> active=new Map<String,Object>{'active'=>true};
        List<Map<String,Object>> pillars=new List<Map<String,Object>>{
            pillar('policy',System.Label.HR_ORG_LBL_HEALTH_POLICY,policyState()),pillar('site',System.Label.HR_ORG_LBL_HEALTH_SITE,present('CCActiveSite',active)),
            pillar('shift',System.Label.HR_ORG_LBL_HEALTH_SHIFT,present('CCAnyShift',null)),pillar('jobs',System.Label.HR_ORG_LBL_HEALTH_JOBS,jobState),
            pillar('device',System.Label.HR_ORG_LBL_HEALTH_DEVICE,present('CCActiveDevice',active)),pillar('guest',System.Label.HR_ORG_LBL_HEALTH_GUEST,guestState())};
        return new Map<String,Object>{'pillars'=>pillars,'jobs'=>jobs};
    }
    private static void lockBase(){HR_DynamicSelector.lockRows('PolicyTimes',new Map<String,Object>{'keys'=>new Set<String>{HR_PolicyService.key(null)}});}
    private static Boolean reconcile(Schedule target,Boolean enable){
        if(target==null || enable==null || target.jobs.size()>1){throw HR_Operations.problem(System.Label.HR_ORG_ERR_JOB);}
        if(enable && target.active() || !enable && target.jobs.isEmpty()){return false;}
        if(target.current()!=null){System.abortJob(target.current().Id);}
        if(enable){if(target.key=='attendance'){System.schedule(target.name,target.cron,new HR_DailyAttendanceCloseBatch());}else{System.schedule(target.name,target.cron,new HR_ContractExpiryBatch());}}
        return true;
    }
    @AuraEnabled public static Boolean initializeWorkspace(){
        authorize();Boolean created=HR_PolicyService.ensureBase();lockBase();Map<String,Schedule> managed=schedules();
        Boolean attendance=reconcile(managed.get('attendance'),true);Boolean expiry=reconcile(managed.get('expiry'),true);return created || attendance || expiry;
    }
    @AuraEnabled public static Boolean setAutomation(String processKey,Boolean enabled){
        authorize();lockBase();try{return reconcile(schedules().get(processKey),enabled);}catch(Exception failed){throw HR_Operations.problem(System.Label.HR_ORG_ERR_JOB);}
    }
}