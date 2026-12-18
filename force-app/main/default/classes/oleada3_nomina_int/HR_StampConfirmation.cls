public with sharing class HR_StampConfirmation implements HR_IRuntimeHandler {
    public void execute(Map<String,Object> context) {
        String provider=HR_PayrollData.text('StampProvider'); HR_IntegrationService.provider(provider);
        String key=provider+':in:'+HR_IntegrationService.reference((String)context.get('event'));
        String fiscal=HR_IntegrationService.reference((String)context.get('reference'));
        List<SObject> receipts=HR_DynamicSelector.lockRows('ReceiptByKey',new Map<String,Object>{'key'=>context.get('receiptKey')});
        if (receipts.isEmpty()) { throw new HR_Exception(System.Label.HR_INT_ERR_PROVIDER); }
        HR_Payroll_Receipt__c receipt=(HR_Payroll_Receipt__c)receipts[0];
        if (HR_PayrollData.period(receipt.HR_Payroll_Period__c,false).HR_Status__c!=HR_PayrollData.text('PayCalculated')) { throw HR_Exception.invalidConfig(); }
        List<SObject> events=HR_DynamicSelector.executeQuery('ProviderEvent',new Map<String,Object>{'eventKey'=>key});
        if (!events.isEmpty()) {
            if (((HR_Integration_Log__c)events[0]).HR_Related_Record_Id__c!=String.valueOf(receipt.Id) || receipt.HR_Fiscal_UUID__c!=fiscal) { throw HR_Exception.invalidConfig(); }
            context.put('accepted',true); return;
        }
        if (receipt.HR_Fiscal_UUID__c!=null && receipt.HR_Fiscal_UUID__c!=fiscal) { throw HR_Exception.invalidConfig(); }
        HR_PayrollData.write(new List<SObject>{new HR_Payroll_Receipt__c(Id=receipt.Id,HR_Fiscal_UUID__c=fiscal,HR_Stamp_Status__c=HR_PayrollData.text('PayStamped'),HR_Error_Message__c=null)},false);
        HR_PayrollData.write(new List<SObject>{HR_IntegrationService.log(provider,'Inbound',key,receipt.Id,204,true)},true);
        HR_PayrollData.evidence(receipt,'CalloutAction'); context.put('accepted',true);
    }
}