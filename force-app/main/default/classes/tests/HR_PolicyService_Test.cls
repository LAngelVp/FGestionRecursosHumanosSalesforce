@isTest private with sharing class HR_PolicyService_Test {
    @isTest static void createsOnceUpdatesAndEnforcesBoundaries(){
        Assert.isTrue(HR_PolicyService.ensureBase());Integer before=Limits.getDmlStatements();Assert.isFalse(HR_PolicyService.ensureBase());Assert.areEqual(before,Limits.getDmlStatements());HR_Policy_Config__c row=HR_PolicyService.load(null);Assert.isNotNull(row.Id);Assert.isFalse(row.HR_Notify_Email__c);
        row.HR_Tolerance_Minutes__c=7;row.HR_Absence_Cutoff_Minutes__c=21;HR_PolicyService.savePolicy(null,row);row=HR_PolicyService.load(null);Datetime start=System.now();List<Integer> minutes=new List<Integer>{-1,0,1,7,8,21,22};List<String> expected=new List<String>{'ontime','ontime','tolerance','tolerance','late','late','absent'};
        for(Integer index=0;index<minutes.size();index++){Assert.areEqual(HR_PolicyService.token(expected[index]),HR_AttendanceService.classify(start.addMinutes(minutes[index]),start,row));}
        row.HR_Tardies_Per_Absence__c=3;row.HR_Absence_Penalty_Value__c=25;Assert.areEqual(100,HR_PracticeCalculator.penalty(row,200,1,5));row.HR_Absence_Penalty_Type__c=HR_PolicyService.token('fixed');Assert.areEqual(50,HR_PracticeCalculator.penalty(row,200,1,5));Assert.areEqual(0,HR_PracticeCalculator.penalty(row,200,0,2));
        row.HR_Tolerance_Minutes__c=row.HR_Absence_Cutoff_Minutes__c;try{HR_PolicyService.savePolicy(null,row);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_POLICY,failure.getMessage());}
        Assert.isNull(HR_PolicyService.load('mx').Id);Assert.isFalse(HR_PolicyService.enabled(row));
    }
    @isTest static void onlyAdminCanManage(){User employee=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(employee,'HR_Empleado_PS');System.runAs(employee){try{HR_PolicyService.load(null);Assert.fail();}catch(AuraHandledException failure){Assert.areEqual(System.Label.HR_ORG_ERR_POLICY,failure.getMessage());}}}
    @isTest static void verifiesExactSenderWithoutSendingMail(){
        String nation=HR_PolicyService.validationCountry(null),address='sender@example.invalid';
        Assert.areEqual(HR_VacationRuleService.primary(),nation);Assert.isFalse(HR_PolicyService.hasVerifiedSender(nation));
        HR_Policy_Config__c policy=HR_PolicyService.defaults(nation);policy.HR_Sender_Email__c=address;HR_PolicyService.savePolicy(nation,policy);
        Assert.areEqual(address,HR_PolicyService.load(nation).HR_Sender_Email__c);Assert.isFalse(HR_PolicyService.hasVerifiedSender(nation));
        Map<String,Object> fields=new Map<String,Object>{'Id'=>OrgWideEmailAddress.SObjectType.getDescribe().getKeyPrefix()+'000000000001','Address'=>address,'IsVerified'=>true};
        SObject verified=(OrgWideEmailAddress)JSON.deserialize(JSON.serialize(fields),OrgWideEmailAddress.class);
        Assert.areEqual(verified.Id,HR_PolicyService.senderMatch(address.toUpperCase(),new List<SObject>{verified}));
        Assert.isNull(HR_PolicyService.senderMatch('other@example.invalid',new List<SObject>{verified}));
        Assert.isNull(HR_PolicyService.senderMatch(address,new List<SObject>{verified,verified}));fields.put('IsVerified',false);
        Assert.isNull(HR_PolicyService.senderMatch(address,new List<SObject>{(OrgWideEmailAddress)JSON.deserialize(JSON.serialize(fields),OrgWideEmailAddress.class)}));
        Assert.areEqual(0,Limits.getEmailInvocations());
    }
}