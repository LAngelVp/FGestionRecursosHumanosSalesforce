@isTest private with sharing class HR_CompanyPolicyService_Test {
    @isTest static void publishesWithFileAndCountsOnlyActiveDistinctPeople(){List<HR_Employee__c> staff=HR_TestDataFactory.coreStaff(3,UserInfo.getUserId());Id policy=HR_TestDataFactory.corePolicy();
        Assert.areEqual(policy,HR_CompanyPolicyService.policies()[0].Id);Assert.areEqual(1,HR_CompanyPolicyService.documents(policy).size());HR_PinService.resetPin(staff[1].Id,'763905');
        Test.startTest();Id direct=HR_CompanyPolicyService.accept(policy,null,null);Assert.isNull(HR_CompanyPolicyService.accept(policy,staff[1].Id,'000000'));Id delegated=HR_CompanyPolicyService.accept(policy,staff[1].Id,'763905');
        try{HR_CompanyPolicyService.accept(policy,null,null);Assert.fail();}catch(AuraHandledException duplicate){Assert.areEqual(System.Label.HR_CORE_ERR_DUPLICATE,duplicate.getMessage());}
        try{HR_CompanyPolicyService.accept(policy,staff[2].Id,'763905');Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_ACCESS,denied.getMessage());}
        Map<String,Integer> stats=HR_CompanyPolicyService.compliance(policy);Assert.areEqual(2,stats.get('accepted'));Assert.areEqual(3,stats.get('total'));Test.stopTest();
        Map<Id,SObject> found=new Map<Id,SObject>(HR_TestDataFactory.byIds(HR_Employee_Policy_Ack__c.SObjectType,new Set<Id>{direct,delegated},new List<Schema.SObjectField>{HR_Employee_Policy_Ack__c.HR_Method__c,HR_Employee_Policy_Ack__c.HR_Accepted_By__c,HR_Employee_Policy_Ack__c.HR_Accepted_At__c}));
        Assert.areEqual(HR_ServiceRequestService.state('own'),found.get(direct).get('HR_Method__c'));Assert.areEqual(HR_ServiceRequestService.state('delegate'),found.get(delegated).get('HR_Method__c'));Assert.areEqual(UserInfo.getUserId(),found.get(delegated).get('HR_Accepted_By__c'));Assert.isNotNull(found.get(delegated).get('HR_Accepted_At__c'));
        Assert.isFalse(Database.insert(new HR_Policy_Ack__c(HR_Company_Policy__c=policy,HR_Employee__c=staff[2].Id),false,AccessLevel.USER_MODE).isSuccess());Assert.isFalse(Database.update(new HR_Company_Policy__c(Id=policy,HR_Version__c='2'),false,AccessLevel.USER_MODE).isSuccess());
        Assert.isFalse(Database.insert(new HR_Employee_Policy_Ack__c(HR_Company_Policy__c=policy,HR_Employee__c=staff[2].Id),false,AccessLevel.USER_MODE).isSuccess());
        HR_Operations.save(new HR_Company_Policy__c(Id=policy,HR_Is_Active__c=false),System.Label.HR_CORE_ERR_DATA);Assert.isTrue(HR_CompanyPolicyService.policies().isEmpty());try{HR_CompanyPolicyService.accept(policy,null,null);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,denied.getMessage());}
    }
    @isTest static void failsClosedForInvalidFilesAndUnprivilegedPublication(){try{HR_CompanyPolicyService.publish('Prueba','1','Privacidad',false,null,'prueba.jpg',null);Assert.fail();}catch(AuraHandledException denied){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,denied.getMessage());}
        User actor=HR_TestDataFactory.minimumUser();HR_TestDataFactory.grantPersona(actor,'HR_Gerente_PS');System.runAs(actor){try{HR_TestDataFactory.corePolicy();Assert.fail();}catch(AuraHandledException denied){Assert.isNotNull(denied.getMessage());}try{HR_CompanyPolicyService.compliance(null);Assert.fail();}catch(AuraHandledException denied){Assert.isNotNull(denied.getMessage());}}}
    @isTest static void filtersVisiblePolicyByCurrentTeamNotEmployeeRecordSharing(){
        User leaderA=HR_TestDataFactory.minimumUser(),leaderB=HR_TestDataFactory.minimumUser(),workerA=HR_TestDataFactory.minimumUser(),workerB=HR_TestDataFactory.minimumUser();
        for(User leader:new List<User>{leaderA,leaderB}){HR_TestDataFactory.grantPersona(leader,'HR_Gerente_PS');}
        for(User worker:new List<User>{workerA,workerB}){HR_TestDataFactory.grantPersona(worker,'HR_Empleado_PS');}
        Id policy;List<HR_Employee__c> staff;
        System.runAs(new User(Id=UserInfo.getUserId())){
            staff=HR_TestDataFactory.coreStaff(5,leaderA.Id);
            HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=staff[2].Id,OwnerId=leaderB.Id,HR_User__c=leaderB.Id),
                new HR_Employee__c(Id=staff[3].Id,HR_User__c=workerA.Id,HR_Manager__c=staff[1].Id),
                new HR_Employee__c(Id=staff[4].Id,OwnerId=leaderB.Id,HR_User__c=workerB.Id,HR_Manager__c=staff[2].Id)},false);
            HR_TestDataFactory.shareEmployee(staff[3].Id,workerA.Id);HR_TestDataFactory.shareEmployee(staff[4].Id,workerB.Id);
            HR_TestDataFactory.shareEmployee(staff[4].Id,leaderA.Id);policy=HR_TestDataFactory.corePolicy();HR_PinService.resetPin(staff[1].Id,'067431');
            List<SObject> shares=new List<SObject>();for(User actor:new List<User>{leaderA,leaderB,workerA,workerB}){
                shares.add(new HR_Company_Policy__Share(ParentId=policy,UserOrGroupId=actor.Id,AccessLevel='Read',RowCause=Schema.HR_Company_Policy__Share.RowCause.Manual));
            }HR_TestDataFactory.persist(shares);
        }
        Test.startTest();Id receiptA,receiptB,delegated;
        System.runAs(workerA){receiptA=HR_CompanyPolicyService.accept(policy,null,null);}
        System.runAs(workerB){receiptB=HR_CompanyPolicyService.accept(policy,null,null);}
        System.runAs(workerA){Assert.areEqual(new Set<Id>{receiptA},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policy,null)).keySet());Assert.isTrue(HR_PolicyService.acknowledgements(policy,staff[4].Id).isEmpty());}
        System.runAs(leaderA){Assert.areEqual(1,HR_TestDataFactory.byIds(HR_Employee__c.SObjectType,new Set<Id>{staff[4].Id},new List<Schema.SObjectField>()).size());
            Assert.isTrue(HR_PolicyService.acknowledgements(policy,staff[4].Id).isEmpty());Assert.areEqual(new Set<Id>{receiptA},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policy,null)).keySet());}
        System.runAs(leaderB){Assert.areEqual(new Set<Id>{receiptB},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policy,null)).keySet());}
        System.runAs(leaderA){Assert.isNull(HR_CompanyPolicyService.accept(policy,staff[1].Id,'000000'));delegated=HR_CompanyPolicyService.accept(policy,staff[1].Id,'067431');Assert.isNotNull(delegated);
            Assert.areEqual(new Set<Id>{delegated,receiptA},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policy,null)).keySet());}
        Assert.areEqual(new Set<Id>{receiptA,receiptB,delegated},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policy,null)).keySet());Test.stopTest();
    }
    @isTest static void userModeDoesNotElevateAnActorWithoutDetailCrud(){
        User leader=HR_TestDataFactory.minimumUser(),otherLeader=HR_TestDataFactory.minimumUser(),worker=HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(leader,'HR_Gerente_PS');HR_TestDataFactory.grantPersona(otherLeader,'HR_Gerente_PS');HR_TestDataFactory.grantPersona(worker,'HR_Empleado_PS');
        Id foreignEmployee,policyId;
        System.runAs(new User(Id=UserInfo.getUserId())){
            List<HR_Employee__c> staff=HR_TestDataFactory.coreStaff(4,leader.Id);foreignEmployee=staff[3].Id;
            HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=staff[1].Id,HR_User__c=worker.Id),
                new HR_Employee__c(Id=staff[2].Id,HR_User__c=otherLeader.Id,OwnerId=otherLeader.Id),
                new HR_Employee__c(Id=foreignEmployee,HR_Manager__c=staff[2].Id,HR_User__c=UserInfo.getUserId())},false);
            HR_TestDataFactory.shareEmployee(staff[1].Id,worker.Id);policyId=HR_TestDataFactory.corePolicy();
            List<SObject> shares=new List<SObject>();for(User actor:new List<User>{leader,worker}){
                shares.add(new HR_Company_Policy__Share(ParentId=policyId,UserOrGroupId=actor.Id,AccessLevel='Read',RowCause=Schema.HR_Company_Policy__Share.RowCause.Manual));
            }HR_TestDataFactory.persist(shares);
            Id ack=HR_CompanyPolicyService.accept(policyId,null,null);
            Assert.areEqual(new Set<Id>{ack},new Map<Id,SObject>(HR_PolicyService.acknowledgements(policyId,foreignEmployee)).keySet());
        }
        for(User actor:new List<User>{leader,worker}){System.runAs(actor){
            Assert.isFalse(HR_Policy_Ack__c.SObjectType.getDescribe().isAccessible());Assert.isFalse(HR_Policy_Ack__c.SObjectType.getDescribe().isCreateable());
            Assert.isTrue(HR_PolicyService.acknowledgements(policyId,foreignEmployee).isEmpty());
            try{HR_DynamicSelector.executeQuery('CoreAckHistory',new Map<String,Object>{'afterId'=>null});Assert.fail();}
            catch(HR_Exception denied){Assert.areEqual(System.Label.HR_GEN_ERR_INVALID_OBJECT,denied.getMessage());}
        }}
    }
    @isTest static void reconcilesWithoutChangingTheOriginalAttestation(){
        List<HR_Employee__c> staff=HR_TestDataFactory.coreStaff(2,UserInfo.getUserId());Id policy=HR_TestDataFactory.corePolicy();
        Assert.areEqual(0,HR_CompanyPolicyService.reconcilePage(null,true).get('examined'));
        Datetime stamp=Datetime.newInstanceGMT(2025,2,3,10,15,0);
        HR_Policy_Ack__c archived=new HR_Policy_Ack__c(HR_Company_Policy__c=policy,HR_Employee__c=staff[1].Id,HR_Accepted_By__c=UserInfo.getUserId(),HR_Accepted_At__c=stamp,HR_Method__c=HR_ServiceRequestService.state('delegate'));
        List<SObject> source=new List<SObject>{archived};Integer before=Limits.getDmlStatements();
        Assert.areEqual(1,HR_CompanyPolicyService.reconcile(source,true).get('missing'));Assert.areEqual(before,Limits.getDmlStatements());
        Assert.areEqual(1,HR_CompanyPolicyService.reconcile(source,false).get('written'));before=Limits.getDmlStatements();
        Assert.areEqual(0,HR_CompanyPolicyService.reconcile(source,false).get('written'));Assert.areEqual(1,HR_CompanyPolicyService.verifyBeneficiaries(new Set<Id>{staff[1].Id}));Assert.areEqual(before,Limits.getDmlStatements());
        List<SObject> copies=HR_PolicyService.acknowledgements(policy,staff[1].Id);Assert.areEqual(1,copies.size());Assert.areEqual(stamp,copies[0].get('HR_Accepted_At__c'));
        archived.HR_Accepted_At__c=stamp.addDays(1);try{HR_CompanyPolicyService.reconcile(source,false);Assert.fail();}catch(AuraHandledException conflict){Assert.areEqual(System.Label.HR_CORE_ERR_DATA,conflict.getMessage());}Assert.areEqual(before,Limits.getDmlStatements());
    }
    @isTest static void transferRevokesReceiptEvenWhenFormerLeaderCanReadDossier(){
        User previous=HR_TestDataFactory.minimumUser(),next=HR_TestDataFactory.minimumUser(),worker=HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(previous,'HR_Gerente_PS');HR_TestDataFactory.grantPersona(next,'HR_Gerente_PS');HR_TestDataFactory.grantPersona(worker,'HR_Empleado_PS');
        List<HR_Employee__c> staff;Id policyId,receipt;
        System.runAs(new User(Id=UserInfo.getUserId())){
            staff=HR_TestDataFactory.coreStaff(3,previous.Id);HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=staff[1].Id,HR_User__c=worker.Id),new HR_Employee__c(Id=staff[2].Id,HR_User__c=next.Id,OwnerId=next.Id)},false);
            HR_TestDataFactory.shareEmployee(staff[1].Id,worker.Id);HR_TestDataFactory.shareEmployee(staff[1].Id,next.Id);policyId=HR_TestDataFactory.corePolicy();
            List<SObject> shares=new List<SObject>();for(User actor:new List<User>{previous,next,worker}){shares.add(new HR_Company_Policy__Share(ParentId=policyId,UserOrGroupId=actor.Id,AccessLevel='Read',RowCause=Schema.HR_Company_Policy__Share.RowCause.Manual));}HR_TestDataFactory.persist(shares);
        }
        List<Integer> outsideTeam=new List<Integer>();Test.startTest();System.runAs(worker){receipt=HR_CompanyPolicyService.accept(policyId,null,null);Assert.isNotNull(receipt);}
        System.runAs(next){Assert.isTrue(HR_PolicyService.acknowledgements(policyId,staff[1].Id).isEmpty());outsideTeam.add(HR_TestDataFactory.byIds(HR_Employee_Policy_Ack__c.SObjectType,new Set<Id>{receipt},new List<Schema.SObjectField>()).size());}
        System.runAs(previous){Assert.areEqual(receipt,HR_PolicyService.acknowledgements(policyId,staff[1].Id)[0].Id);}
        System.runAs(new User(Id=UserInfo.getUserId())){HR_Operations.save(new HR_Employee__c(Id=staff[1].Id,HR_Manager__c=staff[2].Id),System.Label.HR_CORE_ERR_DATA);}
        System.runAs(next){Assert.areEqual(receipt,HR_PolicyService.acknowledgements(policyId,staff[1].Id)[0].Id);}
        System.runAs(previous){Assert.isTrue(HR_PolicyService.acknowledgements(policyId,staff[1].Id).isEmpty());
            Assert.areEqual(1,HR_TestDataFactory.byIds(HR_Employee__c.SObjectType,new Set<Id>{staff[1].Id},new List<Schema.SObjectField>()).size());
            outsideTeam.add(HR_TestDataFactory.byIds(HR_Employee_Policy_Ack__c.SObjectType,new Set<Id>{receipt},new List<Schema.SObjectField>()).size());}Test.stopTest();
        Assert.areEqual(new List<Integer>{0,0},outsideTeam,'Filas de acuse fuera de equipo antes y después del traslado');
    }
}