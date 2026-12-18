public with sharing class HR_PayrollConsoleController {
    public static Boolean closing {get; private set;}
    @AuraEnabled
    public static Id start(Id periodId) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,true);
        if (period.HR_Status__c!=HR_PayrollData.text('PayOpen') || period.HR_Start_Date__c==null || period.HR_End_Date__c==null ||
            period.HR_End_Date__c<period.HR_Start_Date__c || period.HR_End_Date__c>period.HR_Start_Date__c.addMonths(1) || String.isBlank(period.HR_Country_Code__c)) {
            throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN);
        }
        Id job=Database.executeBatch(new HR_PayrollCalculationBatch(periodId),HR_PayrollData.amount('PayBatch'));
        HR_PayrollData.write(new List<SObject>{new HR_Payroll_Period__c(Id=periodId,HR_Status__c=HR_PayrollData.text('PayRunning'),HR_Job_Id__c=String.valueOf(job))},false);
        return job;
    }
    @AuraEnabled(cacheable=true)
    public static Map<String,Object> status(Id periodId) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,false);
        Map<String,Object> response=new Map<String,Object>{'stage'=>period.HR_Status__c};
        if (String.isNotBlank(period.HR_Job_Id__c)) {
            List<SObject> jobs=HR_DynamicSelector.executeQuery('PayrollJob',new Map<String,Object>{'jobId'=>period.HR_Job_Id__c});
            if (!jobs.isEmpty()) { AsyncApexJob job=(AsyncApexJob)jobs[0]; response.put('job',job.Status); response.put('done',job.JobItemsProcessed); response.put('total',job.TotalJobItems); }
        }
        return response;
    }
    @AuraEnabled(cacheable=true)
    public static List<SObject> receipts(Id periodId) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,false);
        if (!HR_PayrollData.finalized(period.HR_Status__c)) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); }
        return HR_PayrollData.window('PayrollReceipts',new Map<String,Object>{'periodId'=>periodId});
    }

    @AuraEnabled(cacheable=true) public static Map<String,Object> summary(Id periodId) {
        Map<String,Object> data=status(periodId); List<SObject> periods=HR_DynamicSelector.executeQuery('EnterprisePayPeriod',new Map<String,Object>{'recordId'=>periodId});
        if (periods.isEmpty()) { throw HR_Exception.invalidConfig(); }
        HR_Payroll_Period__c period=(HR_Payroll_Period__c)periods[0]; List<SObject> items=HR_PayrollData.finalized(period.HR_Status__c)?receipts(periodId):new List<SObject>();
        data.put('gross',period.HR_Total_Gross__c); data.put('deductions',period.HR_Total_Deductions__c); data.put('net',period.HR_Total_Net__c);
        data.put('count',items.size()); data.put('receipts',items); data.put('downloadPath',HR_ConfigService.getText('PdfDownloadPath'));
        data.put('monitorMs',period.HR_Status__c==HR_PayrollData.text('PayRunning')?HR_PayrollData.amount('PayMonitorMs'):null);
        data.put('canClose',period.HR_Status__c==HR_PayrollData.text('PayCalculated'));return data;
    }
    @AuraEnabled(cacheable=true) public static List<SObject> concepts(Id receiptId) {
        HR_PayrollData.authorize(); HR_Payroll_Receipt__c receipt=HR_PayrollData.receipt(receiptId,false);
        if (!HR_PayrollData.finalized(HR_PayrollData.period(receipt.HR_Payroll_Period__c,false).HR_Status__c)) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); }
        return HR_PayrollData.window('ReceiptLines',new Map<String,Object>{'receiptId'=>receiptId});
    }
    @AuraEnabled public static List<SObject> exportConcepts(Id periodId){Set<Id> ids=new Map<Id,SObject>(receipts(periodId)).keySet();return HR_PayrollData.window('ExportConcepts',new Map<String,Object>{'ids'=>ids});}
    @AuraEnabled public static void closePeriod(Id periodId) {
        HR_PayrollData.authorize(); HR_Payroll_Period__c period=HR_PayrollData.period(periodId,true);
        if (period.HR_Status__c!=HR_PayrollData.text('PayCalculated')) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); }
        List<SObject> items=receipts(periodId); if (items.isEmpty()) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); }
        for (SObject item : items) { if (String.isBlank(((HR_Payroll_Receipt__c)item).HR_File_Id__c)) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); } }
        Savepoint checkpoint=Database.setSavepoint();closing=true;
        try {
            HR_PayrollData.write(new List<SObject>{new HR_Payroll_Period__c(Id=periodId,HR_Status__c=HR_PayrollData.text('PayClosed'))},false);
            HR_PayrollData.evidence(period,'PayRunAction');
        } catch(Exception failure) { Database.rollback(checkpoint);throw failure; }
        finally {closing=false;Database.releaseSavepoint(checkpoint);}
    }
}