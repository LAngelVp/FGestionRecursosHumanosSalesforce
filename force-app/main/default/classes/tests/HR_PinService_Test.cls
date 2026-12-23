@isTest private with sharing class HR_PinService_Test {
    @isTest static void throttlesDenialsAndKioskCannotSkipFence(){
        HR_Branch__c site=HR_TestDataFactory.branch('TEST-KIOSK');HR_Shift__c shift=HR_TestDataFactory.shift(Time.newInstance(8,0,0,0),Time.newInstance(17,0,0,0));HR_TestDataFactory.persist(new List<SObject>{shift});
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);staff[0].HR_Status__c=HR_ConfigService.getText('ActiveEmployee');staff[0].HR_Employee_Code__c='KIOSK-T';staff[0].HR_Branch__c=site.Id;staff[0].HR_Shift__c=shift.Id;HR_TestDataFactory.persist(staff);
        Id employee=staff[0].Id;String pin='493017';HR_PinService.resetPin(employee,pin);
        for(Integer attempt=0;attempt<HR_PayrollData.amount('PinMaxFailures');attempt++){Assert.isFalse(HR_PinService.verify(employee,'000000'));}
        Assert.isFalse(HR_PinService.verify(employee,pin));HR_PinService.resetPin(employee,pin);Assert.isTrue(HR_PinService.verify(employee,pin));
        Test.startTest();Assert.areEqual(System.Label.HR_ASI_ERR_PIN,HR_AttendanceService.kiosk('000000',site.Id,19.43,-99.13).get('error'));
        try{HR_AttendanceService.kiosk(pin,null,19.43,-99.13);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_BRANCH,failure.getMessage());}
        try{HR_AttendanceService.kiosk(pin,site.Id,20,-99);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_GEO,failure.getMessage());}
        try{HR_AttendanceService.kiosk(pin,site.Id,null,null);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_GEO,failure.getMessage());}Test.stopTest();
        try{HR_PinService.resetDemo(employee,'1234');Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_PIN,failure.getMessage());}
        try{HR_PinService.resetDemo(employee,pin);Assert.fail();}catch(HR_Exception failure){Assert.areEqual(System.Label.HR_GEN_ERR_CONFIG,failure.getMessage());}
    }
    @isTest static void enforcesSixToEightDigitsIncludingLeadingZero(){
        Id employee=HR_TestDataFactory.activeEmployee(UserInfo.getUserId(),null,UserInfo.getUserId()).Id;
        Assert.areEqual(6,HR_PayrollData.amount('PinMinLength'));Assert.areEqual(8,HR_PayrollData.amount('PinMaxLength'));
        for(String value:new List<String>{'012345','0123456','01234567'}){
            HR_PinService.resetPin(employee,value);Assert.isTrue(HR_PinService.verify(employee,value));
        }
        for(String value:new List<String>{'01234','012345678','12345A'}){
            try{HR_PinService.resetPin(employee,value);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_PIN,failure.getMessage());}
            Assert.isNull(HR_PinService.lookupReference(value));Assert.isFalse(HR_PinService.verify(employee,value));
        }
        Assert.isTrue(HR_PinService.verify(employee,'01234567'));
    }
    @isTest static void employeeCannotResetOrReadVerifier(){User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Empleado_PS');
        System.runAs(actor){Assert.isFalse(HR_Employee__c.HR_Pin_Hash__c.getDescribe().isAccessible());Assert.isFalse(HR_Pin_Control__c.HR_Verifier_Internal__c.getDescribe().isAccessible());
            try{HR_PinService.resetPin(null,'493017');Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_PIN,failure.getMessage());}
            try{HR_AttendanceService.kiosk('493017',null,0,0);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_APR_ERR_DECISION,failure.getMessage());}}
    }
    @isTest static void dedicatedOperatorCanMarkWithoutPersonnelFilePrivileges(){
        User operatorUser=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(operatorUser,'HR_Kiosk_PS');Id employeeId,siteId;
        System.runAs(new User(Id=UserInfo.getUserId())){HR_Shift__c shift=HR_TestDataFactory.shift(Time.newInstance(8,0,0,0),Time.newInstance(17,0,0,0));shift.OwnerId=operatorUser.Id;HR_TestDataFactory.persist(new List<SObject>{shift});
            HR_Branch__c site=HR_TestDataFactory.branch('OPERATOR-TEST');siteId=site.Id;HR_PayrollData.write(new List<SObject>{new HR_Branch__c(Id=site.Id,OwnerId=operatorUser.Id)},false);
            List<HR_Employee__c> staff=HR_TestDataFactory.employees(1);staff[0].OwnerId=operatorUser.Id;staff[0].HR_Status__c=HR_ConfigService.getText('ActiveEmployee');staff[0].HR_Employee_Code__c='OPERATOR-TEST';staff[0].HR_Shift__c=shift.Id;staff[0].HR_Branch__c=site.Id;HR_TestDataFactory.persist(staff);employeeId=staff[0].Id;HR_PinService.resetPin(employeeId,'867341');}
        System.runAs(operatorUser){Assert.isTrue(FeatureManagement.checkPermission('HR_Run_Kiosk'));Assert.isFalse(FeatureManagement.checkPermission('HR_Manage_Enterprise'));Assert.isFalse(HR_Employee__c.HR_Pin_Hash__c.getDescribe().isAccessible());Assert.isFalse(HR_Dossier_Item__c.SObjectType.getDescribe().isAccessible());Assert.isFalse(HR_Payroll_Period__c.SObjectType.getDescribe().isAccessible());
            Assert.isFalse(HR_Pin_Control__c.HR_Verifier_Internal__c.getDescribe().isAccessible());Assert.isFalse(HR_Pin_Control__c.HR_Route__c.getDescribe().isUpdateable());
            Map<String,Object> options=HR_AttendanceService.kioskBranches(null);List<Map<String,Object>> sites=(List<Map<String,Object>>)options.get('branches');Assert.areEqual(1,sites.size());Assert.areEqual(siteId,sites[0].get('id'));
            Assert.areEqual(System.Label.HR_ASI_ERR_PIN,HR_AttendanceService.kiosk('000000',siteId,19.43,-99.13).get('error'));Assert.areEqual(System.Label.HR_ASI_LBL_ENTRY,HR_AttendanceService.kiosk('867341',siteId,19.43,-99.13).get('event'));}
    }
    @isTest static void indexesUniquePinsAndRollsBackConflictingReset(){
        List<HR_Employee__c> staff=HR_TestDataFactory.employees(2);for(HR_Employee__c employee:staff){employee.HR_Status__c=HR_ConfigService.getText('ActiveEmployee');}HR_TestDataFactory.persist(staff);
        HR_PinService.resetPin(staff[0].Id,'671038');HR_PinService.resetPin(staff[1].Id,'085176');
        Test.startTest();Assert.areEqual(staff[0].Id,HR_PinService.identify('671038').Id);Assert.areEqual(staff[1].Id,HR_PinService.identify('085176').Id);
        try{HR_PinService.resetPin(staff[1].Id,'671038');Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_DUP_PIN,failure.getMessage());}
        Assert.isTrue(HR_PinService.verify(staff[1].Id,'085176'));Assert.isTrue(HR_PinService.demoRoutesMatch(new Map<Id,String>{staff[0].Id=>'671038',staff[1].Id=>'085176'}));
        Assert.isFalse(HR_PinService.demoRoutesMatch(new Map<Id,String>{staff[0].Id=>'085176',staff[1].Id=>'671038'}));
        HR_PinService.resetPin(staff[1].Id,'712109');Assert.isNull(HR_PinService.identify('085176'));Assert.areEqual(staff[1].Id,HR_PinService.identify('712109').Id);Test.stopTest();
    }
    @isTest static void unknownPinsBlockEvenWhenTheNextPinIsCorrect(){
        HR_Employee__c employee=HR_TestDataFactory.activeEmployee(UserInfo.getUserId(),null,UserInfo.getUserId());HR_PinService.resetPin(employee.Id,'570981');Integer maximum=HR_PayrollData.amount('PinMaxFailures');
        Test.startTest();for(Integer attempt=0;attempt<maximum;attempt++){Assert.isNull(HR_PinService.identify('999999'));Assert.areEqual(attempt+1==maximum,HR_PinService.kioskLocked);}Assert.isNull(HR_PinService.identify('570981'));Assert.isTrue(HR_PinService.kioskLocked);Test.stopTest();
    }
}