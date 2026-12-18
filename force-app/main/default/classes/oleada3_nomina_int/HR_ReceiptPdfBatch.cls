public with sharing class HR_ReceiptPdfBatch implements Database.Batchable<SObject>,Database.AllowsCallouts {
    private Id periodId;
    @TestVisible private static Blob fixture;
    public HR_ReceiptPdfBatch(Id periodId) { this.periodId=periodId; }
    public Iterable<SObject> start(Database.BatchableContext context) { return HR_PayrollConsoleController.receipts(periodId); }
    public void execute(Database.BatchableContext context,List<SObject> scope) {
        HR_PayrollData.authorize(); Map<Id,Blob> documents=new Map<Id,Blob>();
        for (SObject item : scope) {
            HR_Payroll_Receipt__c receipt=(HR_Payroll_Receipt__c)item;
            if (String.isNotBlank(receipt.HR_File_Id__c)) { continue; }
            PageReference page=Page.HR_PayrollReceiptPDF; page.getParameters().put('id',String.valueOf(receipt.Id));
            Blob content = Test.isRunningTest() ? (fixture == null ? Blob.valueOf(receipt.Name) : fixture) : page.getContentAsPDF();
            documents.put(receipt.Id,content);
        }
        if (documents.isEmpty()) { return; }
        List<SObject> locked=HR_DynamicSelector.lockRows('ReceiptsForFiles',new Map<String,Object>{'ids'=>documents.keySet()});
        if (locked.size()!=documents.size()) { throw HR_Exception.invalidConfig(); }
        List<ContentVersion> versions=new List<ContentVersion>();
        for (SObject item : locked) {
            HR_Payroll_Receipt__c receipt=(HR_Payroll_Receipt__c)item;
            if (String.isBlank(receipt.HR_File_Id__c)) { versions.add(new ContentVersion(Title=receipt.Name,PathOnClient=receipt.Name+'.pdf',
                FirstPublishLocationId=receipt.Id,VersionData=documents.get(receipt.Id),SharingPrivacy='P',HR_Payslip_Employee__c=String.valueOf(receipt.HR_Employee__c))); }
        }
        HR_PayrollData.write(versions,true); List<HR_Payroll_Receipt__c> changes=new List<HR_Payroll_Receipt__c>();
        if (!versions.isEmpty()) { deliver(versions); }
        for (ContentVersion version : versions) { changes.add(new HR_Payroll_Receipt__c(Id=version.FirstPublishLocationId,HR_File_Id__c=String.valueOf(version.Id))); }
        HR_PayrollData.write(changes,false);
    }

    private static void deliver(List<ContentVersion> versions) {
        Map<Id,Id> employeeForVersion=new Map<Id,Id>();
        for (ContentVersion version : versions) { employeeForVersion.put(version.Id,(Id)version.HR_Payslip_Employee__c); }
        List<SObject> staff=HR_DynamicSelector.executeQuery('EnterprisePayees',new Map<String,Object>{'ids'=>new Set<Id>(employeeForVersion.values())});
        Map<Id,Id> users=new Map<Id,Id>();
        for (SObject entry : staff) { users.put(entry.Id,((HR_Employee__c)entry).HR_User__c); }
        List<SObject> files=HR_DynamicSelector.executeQuery('EnterpriseFiles',new Map<String,Object>{'ids'=>employeeForVersion.keySet()});
        if (files.size()!=versions.size() || users.size()!=new Set<Id>(employeeForVersion.values()).size()) { throw HR_Exception.invalidConfig(); }
        List<ContentDocumentLink> links=new List<ContentDocumentLink>();
        for (SObject row : files) {
            ContentVersion file=(ContentVersion)row; Id userId=users.get(employeeForVersion.get(file.Id));
            if (userId!=null && userId!=UserInfo.getUserId()) { links.add(new ContentDocumentLink(ContentDocumentId=file.ContentDocumentId,LinkedEntityId=userId,ShareType='V')); }
        }
        HR_PayrollData.write(links,true);
    }
    public void finish(Database.BatchableContext context) {
        HR_PayrollData.evidence(new HR_Payroll_Period__c(Id=periodId),'PayRunAction');
    }
}