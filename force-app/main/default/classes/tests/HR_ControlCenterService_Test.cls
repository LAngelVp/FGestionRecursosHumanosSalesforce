@isTest private with sharing class HR_ControlCenterService_Test {
    private static Map<String,String> pillarStates(Map<String,Object> data){Map<String,String> result=new Map<String,String>();for(Map<String,Object> item:(List<Map<String,Object>>)data.get('pillars')){result.put((String)item.get('key'),(String)item.get('state'));}return result;}
    private static Map<String,Object> job(Map<String,Object> health,String key){for(Map<String,Object> item:(List<Map<String,Object>>)health.get('jobs')){if(item.get('key')==key){return item;}}Assert.fail('Proceso ausente');return null;}
    @isTest static void initializesOnlyMissingPartsAndPausesByKey(){
        System.runAs(new User(Id=UserInfo.getUserId())){
            Map<String,String> before=pillarStates(HR_ControlCenterService.getSystemHealth());Assert.areEqual(new Set<String>{'policy','site','shift','jobs','device','guest'},before.keySet());Assert.areEqual('pending',before.get('policy'));Assert.areEqual('pending',before.get('site'));Assert.areEqual('pending',before.get('shift'));Assert.areEqual('pending',before.get('device'));
            Test.startTest();Assert.isTrue(HR_ControlCenterService.initializeWorkspace());Map<String,Object> first=HR_ControlCenterService.getSystemHealth();Assert.areEqual('ok',pillarStates(first).get('policy'));Assert.areEqual('ok',pillarStates(first).get('jobs'));Assert.isNotNull(job(first,'attendance').get('next'));Assert.areEqual(HR_ConfigService.getText('CloseCron'),job(first,'attendance').get('effectiveCron'));
            Id policyId=HR_PolicyService.policy('PolicyTimes',null).Id;Integer writes=Limits.getDmlStatements();Assert.isFalse(HR_ControlCenterService.initializeWorkspace());Assert.areEqual(writes,Limits.getDmlStatements());Assert.areEqual(policyId,HR_PolicyService.policy('PolicyTimes',null).Id);
            Assert.isTrue(HR_ControlCenterService.setAutomation('attendance',false));Assert.isFalse(HR_ControlCenterService.setAutomation('attendance',false));Map<String,Object> partial=HR_ControlCenterService.getSystemHealth();Assert.areEqual('warning',pillarStates(partial).get('jobs'));Assert.areEqual(true,job(partial,'expiry').get('active'));Assert.isNull(job(partial,'attendance').get('next'));
            Assert.isTrue(HR_ControlCenterService.setAutomation('attendance',true));Assert.isFalse(HR_ControlCenterService.setAutomation('attendance',true));Assert.isTrue(HR_ControlCenterService.setAutomation('attendance',false));Assert.isTrue(HR_ControlCenterService.setAutomation('expiry',false));Test.stopTest();
            try{HR_ControlCenterService.setAutomation('unknown',false);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_JOB,failure.getMessage());}
        }
    }
    @isTest static void observesPersistedOperationalData(){System.runAs(new User(Id=UserInfo.getUserId())){HR_Branch__c site=HR_TestDataFactory.branch('CC-HEALTH');HR_TestDataFactory.persist(new List<SObject>{HR_TestDataFactory.shift(Time.newInstance(8,0,0,0),Time.newInstance(17,0,0,0))});HR_KioskDevices.enroll('Tablet CI salud',site.Id);Map<String,String> live=pillarStates(HR_ControlCenterService.getSystemHealth());Assert.areEqual('ok',live.get('device'));Assert.areEqual('ok',live.get('site'));Assert.areEqual('ok',live.get('shift'));}}
    @isTest static void resolvesClassOnlyEntitlementWithoutCreatingOrModifyingGuest(){
        User simulated=HR_TestDataFactory.minimumUser();List<SObject> candidates=new List<SObject>{simulated};
        Assert.areEqual('pending',HR_ControlCenterService.guestAccess(new List<SObject>()));
        Assert.areEqual('pending',HR_ControlCenterService.guestAccess(candidates));
        HR_Query_Config__mdt profileSet=new HR_Query_Config__mdt(Object_API_Name__c=PermissionSet.SObjectType.getDescribe().getName(),Fields_CSV__c=PermissionSet.Id.getDescribe().getName(),Where_Clause__c=PermissionSet.ProfileId.getDescribe().getName()+' = :profile',Query_Limit__c=HR_ConfigService.getDefaultQueryLimit(),Is_Active__c=true);
        List<SObject> owner=HR_DynamicSelector.executePlan(profileSet,new Map<String,Object>{'profile'=>simulated.ProfileId});Assert.areEqual(1,owner.size());
        Assert.isTrue(HR_ControlCenterService.hasClassGrant(new Set<Id>(),new Set<Id>{simulated.ProfileId},new Set<Id>{owner[0].Id}),'Acceso exclusivamente por perfil');
        String guestSet=(String)HR_PolicyService.settings('CCRoles').get('guest');
        List<SObject> unassigned=HR_DynamicSelector.executeQuery('PermissionByName',new Map<String,Object>{'permissionName'=>guestSet});Assert.areEqual(1,unassigned.size());
        Assert.isFalse(HR_ControlCenterService.hasClassGrant(new Set<Id>{simulated.Id},new Set<Id>{simulated.ProfileId},new Set<Id>{unassigned[0].Id}),'Set no asignado y no perteneciente al perfil');
        HR_TestDataFactory.grantPersona(simulated,guestSet);
        Assert.areEqual('ok',HR_ControlCenterService.guestAccess(candidates));
        System.runAs(simulated){Assert.isFalse(HR_Employee__c.SObjectType.getDescribe().isAccessible());Assert.isFalse(HR_Kiosk_Device__c.SObjectType.getDescribe().isAccessible());}
    }
    @isTest static void employeeHasNoAdministrativeEndpoints(){User caller=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(caller,'HR_Empleado_PS');System.runAs(caller){
        try{HR_ControlCenterService.getSystemHealth();Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_CENTER,failure.getMessage());}
        try{HR_ControlCenterService.initializeWorkspace();Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_CENTER,failure.getMessage());}
        try{HR_ControlCenterService.setAutomation('expiry',false);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_CENTER,failure.getMessage());}
    }}
}