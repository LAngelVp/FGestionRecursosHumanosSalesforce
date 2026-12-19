@isTest private with sharing class HR_PublicKioskService_Test {
    @isTest static void classOnlyAccessPairsAndRevocationIsImmediate(){
        User caller=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(caller,'HR_Kiosk_Guest_PS');
        Id admin=UserInfo.getUserId(),deviceId;String token;String name='CI-PAIR';
        System.runAs(new User(Id=admin)){
            HR_Branch__c site=HR_TestDataFactory.branch(name);token=HR_KioskDevices.enroll('Tablet CI',site.Id);
            List<SObject> devices=HR_KioskDevices.devices();Assert.areEqual(1,devices.size());deviceId=devices[0].Id;
        }
        Test.startTest();
        System.runAs(caller){
            for(Schema.SObjectType kind:new List<Schema.SObjectType>{HR_Employee__c.SObjectType,HR_Branch__c.SObjectType,HR_Kiosk_Device__c.SObjectType,HR_Pin_Control__c.SObjectType,HR_Attendance_Log__c.SObjectType,HR_Shift__c.SObjectType,HR_Policy_Config__c.SObjectType,HR_Audit_Log__c.SObjectType}){
                Assert.isFalse(kind.getDescribe().isAccessible());Assert.isFalse(kind.getDescribe().isUpdateable());
            }
            Assert.isFalse(HR_Employee__c.HR_Pin_Hash__c.getDescribe().isAccessible());Assert.isFalse(HR_Kiosk_Device__c.HR_Token_Hash__c.getDescribe().isAccessible());
            Integer before=Limits.getDmlStatements();Map<String,Object> paired=HR_PublicKioskService.pair(token);
            Assert.areEqual(new Map<String,Object>{'ok'=>true,'branchName'=>name,'employeeName'=>null,'eventLabel'=>null,'timeLabel'=>null,'error'=>null},paired);Assert.areEqual(before,Limits.getDmlStatements());
            Map<String,Object> denied=HR_PublicKioskService.pair('invalid');Assert.areEqual(false,denied.get('ok'));Assert.isNull(denied.get('branchName'));Assert.areEqual(denied,HR_PublicKioskService.pair(EncodingUtil.convertToHex(Crypto.generateAesKey(256))));
        }
        System.runAs(new User(Id=admin)){HR_KioskDevices.setActive(deviceId,false);}
        System.runAs(caller){Map<String,Object> denied=HR_PublicKioskService.pair(token);Assert.areEqual(false,denied.get('ok'));Assert.isNull(denied.get('branchName'));Assert.areEqual(denied,HR_PublicKioskService.punch(token,'123456',19.43,-99.13));Assert.areEqual(0,Limits.getCallouts());}
        Test.stopTest();
    }
}