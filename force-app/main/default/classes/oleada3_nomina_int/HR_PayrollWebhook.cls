@RestResource(urlMapping='/hr/webhooks/v1/*')
global with sharing class HR_PayrollWebhook {
    private class Confirmation { public String event; public String reference; public String receiptKey; }
    @HttpPost global static void receive() {
        RestResponse response=RestContext.response;
        if (!FeatureManagement.checkPermission('HR_Receive_Webhook')) { response.statusCode=403; return; }
        Blob body=RestContext.request.requestBody;
        if (body==null || body.size()>HR_PayrollData.amount('WebhookMaxBytes')) { response.statusCode=400; return; }
        Savepoint checkpoint=Database.setSavepoint();
        try {
            Confirmation message=(Confirmation)JSON.deserializeStrict(body.toString(),Confirmation.class);
            if (message==null || String.isBlank(message.receiptKey)) { throw HR_Exception.invalidConfig(); }
            Map<String,Object> arguments=new Map<String,Object>{'event'=>message.event,'reference'=>message.reference,'receiptKey'=>message.receiptKey};
            HR_RuntimeDispatcher.dispatch('PAYROLL.CONFIRM',arguments);
            if (arguments.get('accepted')!=true) { throw HR_Exception.invalidConfig(); } response.statusCode=204;
        } catch (Exception failure) { Database.rollback(checkpoint); response.statusCode=400; }
        finally { Database.releaseSavepoint(checkpoint); }
    }
}