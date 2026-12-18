public with sharing class HR_PayrollStampQueueable implements Queueable,Database.AllowsCallouts {
    private Id receiptId; private String providerKey;
    public HR_PayrollStampQueueable(Id receiptId,String providerKey) { this.receiptId=receiptId; this.providerKey=providerKey; }
    @AuraEnabled
    public static Id submit(Id receiptId,Boolean bank) {
        HR_PayrollData.authorize(); String key=HR_PayrollData.text(bank==true?'BankProvider':'StampProvider');
        HR_IntegrationService.provider(key); return System.enqueueJob(new HR_PayrollStampQueueable(receiptId,key));
    }
    public void execute(QueueableContext context) {
        HR_PayrollData.authorize(); HR_IntegrationService.provider(providerKey);
        Boolean stamping=providerKey==HR_PayrollData.text('StampProvider');
        if (!stamping && providerKey!=HR_PayrollData.text('BankProvider')) { throw HR_Exception.invalidConfig(); }
        HR_Payroll_Receipt__c receipt=HR_PayrollData.receipt(receiptId,false); String key=providerKey+':'+receipt.HR_Key__c;
        if (!HR_DynamicSelector.executeQuery('ProviderEvent',new Map<String,Object>{'eventKey'=>key}).isEmpty()) { return; }
        String required=HR_PayrollData.text(stamping?'PayPending':'PayStamped');
        if (receipt.HR_Stamp_Status__c!=required || HR_PayrollData.period(receipt.HR_Payroll_Period__c,false).HR_Status__c!=HR_PayrollData.text('PayCalculated')) { throw new HR_Exception(System.Label.HR_INT_ERR_PROVIDER); }
        Integer status; String externalRef; Boolean ok=false;
        try {
            HttpResponse response=HR_IntegrationService.send(providerKey,receipt); status=response.getStatusCode();
            if (status>=200 && status<300) {
                Map<String,Object> body=(Map<String,Object>)JSON.deserializeUntyped(response.getBody());
                externalRef=HR_IntegrationService.reference((String)body.get('reference')); ok=body.get('accepted')==true;
            }
        } catch (Exception failure) { ok=false; }
        HR_Payroll_Receipt__c locked=HR_PayrollData.receipt(receiptId,true);
        if (!HR_DynamicSelector.executeQuery('ProviderEvent',new Map<String,Object>{'eventKey'=>key}).isEmpty()) { return; }
        if (stamping && locked.HR_Stamp_Status__c==required) {
            HR_PayrollData.write(new List<SObject>{new HR_Payroll_Receipt__c(Id=receiptId,HR_Stamp_Status__c=HR_PayrollData.text(ok?'PayStamped':'PayStampError'),
                HR_Fiscal_UUID__c=ok?externalRef:null,HR_Error_Message__c=ok?null:System.Label.HR_INT_ERR_PROVIDER)},false);
        }
        HR_PayrollData.write(new List<SObject>{HR_IntegrationService.log(providerKey,'Outbound',key,receiptId,status,ok)},true);
        HR_PayrollData.evidence(locked,'CalloutAction');
    }
}