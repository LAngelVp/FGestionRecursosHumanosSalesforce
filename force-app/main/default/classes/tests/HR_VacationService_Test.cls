@isTest
private with sharing class HR_VacationService_Test {
    @isTest static void twoDistinctApproversConsumeOnceAndAuditBothOutcomes() {
        User installer = new User(Id = UserInfo.getUserId());
        User manager = HR_TestDataFactory.minimumUser(); HR_TestDataFactory.grantPersona(manager,'HR_Gerente_PS');
        User applicant = HR_TestDataFactory.minimumUser(manager.Id); HR_TestDataFactory.grantPersona(applicant,'HR_Empleado_PS');
        HR_Employee__c employee; Date day = Date.today(); String kind = HR_ConfigService.getText('VacationKind');
        System.runAs(installer) {
            employee = HR_TestDataFactory.activeEmployee(applicant.Id,null,applicant.Id);
            HR_TestDataFactory.shareEmployee(employee.Id,manager.Id);
            HR_PinService.resetPin(employee.Id,'684207');
        }
        System.runAs(applicant) {
            try { HR_VacationService.request(day,day,kind,null); Assert.fail(); }
            catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_VAC_ERR_BALANCE,failure.getMessage()); }
        }
        System.runAs(installer) { HR_AccrualService.anniversaries(new List<Id>{employee.Id}); }
        Id favorable; Id rejected; Id waiting; Decimal initial;
        System.runAs(applicant) {
            initial = HR_VacationService.available();
            favorable = HR_VacationService.requestVerified(employee.Id,'684207',day,day,kind,null);
            rejected = HR_VacationService.requestVerified(employee.Id,'684207',day,day,kind,null);
            waiting = HR_VacationService.requestVerified(employee.Id,'684207',day,day,kind,null);
            Assert.areEqual(3,HR_VacationService.mine().size());
            Assert.isTrue(HR_VacationService.inbox().isEmpty());
            denyDecision(favorable);
        }
        System.runAs(manager) {
            Assert.areEqual(3,HR_VacationService.inbox().size());
            HR_VacationService.decideWithComment(favorable,true,'Conforme del jefe'); HR_VacationService.decide(rejected,false); HR_VacationService.decide(waiting,true);
            denyDecision(favorable);
        }
        System.runAs(installer) {
            Assert.isTrue(FeatureManagement.checkPermission('HR_Approve_Leave'));
            Assert.areEqual(2,HR_VacationService.inbox().size());
            HR_VacationService.decideWithComment(favorable,true,'Revisada por RH'); denyDecision(favorable);
            List<SObject> printable=HR_DynamicSelector.executeQuery('LeavePrint',new Map<String,Object>{'requestId'=>favorable});Assert.isFalse(printable.isEmpty());
            Assert.areEqual(true,printable[0].get(HR_Leave_Request__c.HR_Verified_By_PIN__c));Assert.areEqual(manager.Id,printable[0].get(HR_Leave_Request__c.HR_Manager_Decided_By__c));
            List<SObject> notification=HR_TestDataFactory.byIds(HR_Leave_Request__c.SObjectType,new Set<Id>{favorable},new List<Schema.SObjectField>{HR_Leave_Request__c.HR_Notification_Sent__c,HR_Leave_Request__c.HR_Requested_By__c});Assert.isFalse(notification.isEmpty());Assert.areEqual(true,notification[0].get(HR_Leave_Request__c.HR_Notification_Sent__c));Assert.areEqual(applicant.Id,notification[0].get(HR_Leave_Request__c.HR_Requested_By__c));
            Test.setCurrentPage(Page.HR_LeaveRequestPDF);ApexPages.currentPage().getParameters().put('id',String.valueOf(favorable));Assert.areEqual(favorable,new HR_LeaveRequestPDFController().leave.Id);
            List<SObject> notes=HR_TestDataFactory.byIds(HR_Leave_Request__c.SObjectType,new Set<Id>{favorable},new List<Schema.SObjectField>{HR_Leave_Request__c.HR_Manager_Comment__c,HR_Leave_Request__c.HR_HR_Comment__c,HR_Leave_Request__c.HR_Comments__c});
            Assert.isFalse(notes.isEmpty());Assert.areEqual('Conforme del jefe',notes[0].get(HR_Leave_Request__c.HR_Manager_Comment__c));Assert.areEqual('Revisada por RH',notes[0].get(HR_Leave_Request__c.HR_HR_Comment__c));Assert.isNull(notes[0].get(HR_Leave_Request__c.HR_Comments__c));
            Map<String,Object> filters = new Map<String,Object>{'keys' => new Set<String>{String.valueOf(favorable)},'action' => HR_ConfigService.getText('DecisionAction')};
            List<SObject> evidence = HR_DynamicSelector.executeQuery('AuditByAction',filters);
            Assert.areEqual(1,evidence.size()); Assert.isFalse(evidence.isEmpty());
            Assert.areEqual(installer.Id,((HR_Audit_Log__c)evidence[0]).HR_Executed_By__c);
            filters.put('keys',new Set<String>{String.valueOf(rejected)}); filters.put('action',HR_ConfigService.getText('AuditUpdate'));
            Assert.areEqual(1,HR_DynamicSelector.executeQuery('AuditByAction',filters).size());
        }
        System.runAs(applicant) { Assert.areEqual(initial-1,HR_VacationService.available());List<SObject> kpi=HR_VacationService.balanceSummary();Assert.isFalse(kpi.isEmpty());Assert.areEqual(initial,kpi[0].get(HR_Vacation_Balance__c.HR_Entitled_Days__c));Assert.areEqual(1,kpi[0].get(HR_Vacation_Balance__c.HR_Taken_Days__c)); }
        System.runAs(installer) {
            List<SObject> accounts = HR_DynamicSelector.executeQuery('BalanceByKey',new Map<String,Object>{'key' => HR_Operations.key(employee.Id,day.year())});
            Assert.isFalse(accounts.isEmpty()); HR_Operations.save(new HR_Vacation_Balance__c(Id=accounts[0].Id,HR_Taken_Days__c=initial),System.Label.HR_VAC_ERR_BALANCE);
            try { HR_VacationService.decide(waiting,true); Assert.fail(); }
            catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_VAC_ERR_BALANCE,failure.getMessage()); }
            Assert.areEqual(1,HR_VacationService.inbox().size()); HR_VacationService.decide(waiting,false);
        }
    }

    private static void denyDecision(Id recordId) {
        try { HR_VacationService.decide(recordId,true); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_APR_ERR_DECISION,failure.getMessage()); }
    }

    @isTest static void rejectsInvalidDatesBeforeRequestAndMissingManager() {
        try { HR_VacationService.request(null,Date.today(),null,null); Assert.fail(); }
        catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_VAC_ERR_BALANCE,failure.getMessage()); }
        denyDecision(null);
        User worker = HR_TestDataFactory.minimumUser(); HR_TestDataFactory.grantPersona(worker,'HR_Empleado_PS');
        System.runAs(new User(Id=UserInfo.getUserId())) { HR_TestDataFactory.activeEmployee(worker.Id,null,worker.Id); }
        System.runAs(worker) {
            try { HR_VacationService.request(Date.today(),Date.today(),HR_ConfigService.getText('VacationKind'),null); Assert.fail(); }
            catch (AuraHandledException failure) { Assert.areEqual(System.Label.HR_APR_ERR_DECISION,failure.getMessage()); }
        }
    }
}