public with sharing class HR_PayrollConsoleController {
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
        if (period.HR_Status__c!=HR_PayrollData.text('PayCalculated')) { throw HR_Operations.problem(System.Label.HR_NOM_ERR_RUN); }
        return HR_PayrollData.window('PayrollReceipts',new Map<String,Object>{'periodId'=>periodId});
    }
}