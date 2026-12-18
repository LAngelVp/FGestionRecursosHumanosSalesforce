@isTest private with sharing class HR_Geofence_Test {
    @isTest static void evaluatesDistanceAndBothSidesOfFence(){
        HR_Branch__c site=HR_TestDataFactory.branch('TEST-FENCE');Double meters=HR_Geofence.distance(0,0,0,1);Assert.isTrue(meters>111000 && meters<112000);
        HR_Employee__c employee=HR_TestDataFactory.activeEmployee(UserInfo.getUserId(),null,UserInfo.getUserId());Assert.isFalse(HR_AttendanceService.requiresLocation());
        HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=employee.Id,HR_Branch__c=site.Id)},false);Assert.isTrue(HR_AttendanceService.requiresLocation());
        Assert.areEqual(site.Id,HR_Geofence.check(site.Id,site.Id,19.4302,-99.13).Id);
        for(Decimal latitude:new List<Decimal>{null,19.44,91}){try{HR_Geofence.check(site.Id,null,latitude,latitude==null?null:-99.13);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_GEO,failure.getMessage());}}
        try{HR_Geofence.check(null,site.Id,0,0);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_BRANCH,failure.getMessage());}
        HR_PayrollData.write(new List<SObject>{new HR_Branch__c(Id=site.Id,HR_Is_Active__c=false)},false);
        try{HR_Geofence.check(site.Id,null,19.43,-99.13);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ASI_ERR_BRANCH,failure.getMessage());}
    }
}