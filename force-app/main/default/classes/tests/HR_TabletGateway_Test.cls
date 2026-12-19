@isTest private with sharing class HR_TabletGateway_Test {
    private class Fixture {User caller;Id site,worker,device;String first,second,other,employeeName;String pin='920174';}
    private static Fixture prepare(){
        Fixture fixture=new Fixture();fixture.caller=HR_TestDataFactory.minimumUser();Id admin=UserInfo.getUserId();
        System.runAs(new User(Id=admin)){
            HR_Branch__c site=HR_TestDataFactory.branch('CI-TABLET'),other=HR_TestDataFactory.branch('CI-OTHER');fixture.site=site.Id;
            HR_Shift__c shift=HR_TestDataFactory.shift(Time.newInstance(8,0,0,0),Time.newInstance(17,0,0,0));HR_TestDataFactory.persist(new List<SObject>{shift});HR_Employee__c worker=HR_TestDataFactory.activeEmployee(null,shift.Id,admin);fixture.worker=worker.Id;fixture.employeeName=worker.HR_First_Name__c+' '+worker.HR_Last_Name__c;
            HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=worker.Id,HR_Branch__c=site.Id)},false);HR_PinService.resetPin(worker.Id,fixture.pin);
            fixture.first=HR_KioskDevices.enroll('Tablet A',site.Id);List<SObject> devices=HR_KioskDevices.devices();Assert.areEqual(1,devices.size());fixture.device=devices[0].Id;
            fixture.second=HR_KioskDevices.enroll('Tablet B',site.Id);fixture.other=HR_KioskDevices.enroll('Tablet C',other.Id);
        }
        return fixture;
    }
    private static Map<String,Object> mark(String token,String pin,Decimal lat,Decimal lon){
        Map<String,Object> result=HR_PublicKioskService.punch(token,pin,lat,lon);Assert.areEqual(new Set<String>{'ok','branchName','employeeName','eventLabel','timeLabel','error'},result.keySet());
        if(result.get('ok')==false){for(String field:new List<String>{'branchName','employeeName','eventLabel','timeLabel'}){Assert.isNull(result.get(field));}Assert.isNotNull(result.get('error'));}return result;
    }
    @isTest static void zeroCrudCompletesOneDayWithSparseLastSeenAndAudit(){
        Fixture fixture=prepare();Date day=Date.today();Datetime start=Datetime.newInstanceGMT(day,Time.newInstance(14,0,0,0));
        List<String> events=new List<String>{System.Label.HR_ASI_LBL_ENTRY,System.Label.HR_ASI_LBL_LUNCH_OUT,System.Label.HR_ASI_LBL_LUNCH_IN,System.Label.HR_ASI_LBL_EXIT};Integer interval=Integer.valueOf(HR_ConfigService.getText('TabletSeenSeconds'));
        Test.startTest();System.runAs(fixture.caller){
            Assert.isFalse(HR_Attendance_Log__c.SObjectType.getDescribe().isCreateable());Assert.isFalse(HR_Kiosk_Device__c.SObjectType.getDescribe().isAccessible());Assert.isFalse(FeatureManagement.checkPermission('HR_Run_Kiosk'));
            for(Integer index=0;index<events.size();index++){HR_TabletGateway.testClock=index<2?start.addSeconds(index):start.addMinutes(index*60);Integer before=Limits.getDmlRows();Map<String,Object> result=mark(fixture.first,fixture.pin,19.43,-99.13);
                Assert.areEqual(true,result.get('ok'),'Marcaje '+index+': '+String.valueOf(result.get('error')));Assert.areEqual(events[index],result.get('eventLabel'));Assert.areEqual(fixture.employeeName,result.get('employeeName'));Assert.areEqual('CI-TABLET',result.get('branchName'));Assert.isNotNull(result.get('timeLabel'));if(index==1 && interval>1){Assert.areEqual(2,Limits.getDmlRows()-before,'Solo marcaje y auditoría');}}
            Assert.areEqual(System.Label.HR_ASI_ERR_CLOSED,mark(fixture.second,fixture.pin,19.43,-99.13).get('error'));Assert.areEqual(0,Limits.getCallouts());
        }
        List<SObject> rows=HR_DynamicSelector.executeQuery('KioskDay',new Map<String,Object>{'key'=>HR_Operations.key(fixture.worker,day)});Assert.areEqual(1,rows.size());HR_Attendance_Log__c record=(HR_Attendance_Log__c)rows[0];Assert.areEqual(start,record.HR_Check_In__c);Assert.areEqual(start.addSeconds(1),record.HR_Lunch_Out__c);Assert.areEqual(start.addHours(2),record.HR_Lunch_In__c);Assert.areEqual(start.addHours(3),record.HR_Check_Out__c);
        Map<String,Object> filter=new Map<String,Object>{'keys'=>new Set<String>{String.valueOf(record.Id)},'action'=>HR_ConfigService.getText('AuditUpdate')};List<SObject> logs=HR_DynamicSelector.executeQuery('AuditByAction',filter);Assert.areEqual(3,logs.size());
        List<SObject> seen=HR_TestDataFactory.byIds(HR_Kiosk_Device__c.SObjectType,new Set<Id>{fixture.device},new List<Schema.SObjectField>{HR_Kiosk_Device__c.HR_Last_Seen__c});Assert.areEqual(start.addHours(3),seen[0].get('HR_Last_Seen__c'));Test.stopTest();
    }
    @isTest static void denialsAreIsolatedAndExpire(){
        Fixture fixture=prepare();Datetime start=Datetime.newInstanceGMT(Date.today(),Time.newInstance(16,0,0,0));HR_TabletGateway.testClock=start;
        System.runAs(new User(Id=UserInfo.getUserId())){HR_Policy_Config__c policy=HR_PolicyService.defaults(null);policy.HR_Max_Pin_Failures__c=2;HR_PolicyService.savePolicy(null,policy);}
        Test.startTest();System.runAs(fixture.caller){
            Assert.areEqual(System.Label.HR_ASI_ERR_GEO,mark(fixture.first,fixture.pin,21,-99.13).get('error'));Assert.areEqual(System.Label.HR_ASI_ERR_GEO,mark(fixture.first,fixture.pin,null,null).get('error'));
            Assert.areEqual(System.Label.HR_ASI_ERR_PIN,mark(fixture.other,fixture.pin,19.43,-99.13).get('error'));
            Assert.areEqual(System.Label.HR_ASI_ERR_PIN,mark(fixture.first,'000000',19.43,-99.13).get('error'));Assert.areEqual(System.Label.HR_ASI_ERR_LOCKED,mark(fixture.first,'000000',19.43,-99.13).get('error'));
            Assert.areEqual(System.Label.HR_ASI_ERR_LOCKED,mark(fixture.first,fixture.pin,19.43,-99.13).get('error'));Assert.areEqual(System.Label.HR_ASI_LBL_ENTRY,mark(fixture.second,fixture.pin,19.43,-99.13).get('eventLabel'));
            HR_TabletGateway.testClock=start.addMinutes(HR_PayrollData.amount('PinWaitMinutes')+1);Assert.areEqual(System.Label.HR_ASI_LBL_LUNCH_OUT,mark(fixture.first,fixture.pin,19.43,-99.13).get('eventLabel'));
        }Test.stopTest();
    }
    @isTest static void disabledFenceAndInactiveEmployee(){
        Fixture fixture=prepare();Id admin=UserInfo.getUserId();System.runAs(new User(Id=admin)){HR_Policy_Config__c policy=HR_PolicyService.defaults(null);policy.HR_Geo_Enabled__c=false;HR_PolicyService.savePolicy(null,policy);}
        Test.startTest();System.runAs(fixture.caller){Assert.areEqual(true,mark(fixture.first,fixture.pin,null,null).get('ok'));}
        System.runAs(new User(Id=admin)){HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=fixture.worker,HR_Status__c='Inactivo')},false);}
        System.runAs(fixture.caller){Assert.areEqual(System.Label.HR_ASI_ERR_PIN,mark(fixture.first,fixture.pin,null,null).get('error'));}Test.stopTest();
    }
}