@isTest
private with sharing class HR_ReceiptPdfBatch_Test {
    @isTest static void employeeReceivesOnlyTheirFileWithoutPeriodAccess() {
        User owner=HR_TestDataFactory.minimumUser(),other=HR_TestDataFactory.minimumUser();
        HR_TestDataFactory.grantPersona(owner,'HR_Empleado_PS');HR_TestDataFactory.grantPersona(other,'HR_Empleado_PS');Id versionId;
        System.runAs(new User(Id=UserInfo.getUserId())) {
            HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt();List<SObject> items=HR_PayrollConsoleController.receipts(receipt.HR_Payroll_Period__c);Assert.isFalse(items.isEmpty());
            Id employee=(Id)items[0].get(HR_Payroll_Receipt__c.HR_Employee__c);
            HR_PayrollData.write(new List<SObject>{new HR_Employee__c(Id=employee,OwnerId=owner.Id,HR_User__c=owner.Id)},false);
            List<HR_Employee__c> fixture=HR_TestDataFactory.employees(2);fixture[1].HR_User__c=other.Id;fixture[1].OwnerId=other.Id;HR_TestDataFactory.persist(new List<SObject>{fixture[1]});
            HR_ReceiptPdfBatch.fixture=Blob.valueOf('private document');new HR_ReceiptPdfBatch(receipt.HR_Payroll_Period__c).execute(null,items);
            versionId=(Id)HR_PayrollData.receipt(receipt.Id,false).HR_File_Id__c;
            List<Database.SaveResult> relink=Database.update(new List<HR_Employee__c>{new HR_Employee__c(Id=employee,HR_User__c=other.Id)},false,AccessLevel.USER_MODE);
            Assert.isFalse(relink.isEmpty());Assert.isFalse(relink[0].isSuccess());
        }
        System.runAs(owner){Assert.isFalse(HR_Payroll_Period__c.SObjectType.getDescribe().isAccessible());List<Map<String,Object>> files=HR_Operations.myPayslips();Assert.areEqual(1,files.size());Assert.isFalse(files.isEmpty());Assert.areEqual(versionId,files[0].get('Id'));Assert.areEqual(HR_ConfigService.getText('PdfDownloadPath')+versionId,files[0].get('url'));}
        System.runAs(other){Assert.isTrue(HR_Operations.myPayslips().isEmpty());Assert.isTrue(HR_DynamicSelector.executeQuery('EnterpriseFiles',new Map<String,Object>{'ids'=>new Set<Id>{versionId}}).isEmpty());Assert.isTrue(HR_AttendanceService.history().isEmpty());}
    }
    @isTest static void persistsVersionOnceUnderItsReceipt() {
        HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt(); HR_ReceiptPdfBatch batch=new HR_ReceiptPdfBatch(receipt.HR_Payroll_Period__c);
        List<SObject> scope=new List<SObject>(); for (SObject item : batch.start(null)) { scope.add(item); }
        Assert.areEqual(1,scope.size()); HR_ReceiptPdfBatch.fixture=Blob.valueOf('synthetic-document'); batch.execute(null,scope);
        String version=HR_PayrollData.receipt(receipt.Id,false).HR_File_Id__c; Assert.isNotNull(version);
        batch.execute(null,scope); batch.finish(null); Assert.areEqual(version,HR_PayrollData.receipt(receipt.Id,false).HR_File_Id__c);
    }
}