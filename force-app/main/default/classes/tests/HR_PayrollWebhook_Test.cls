@isTest
private with sharing class HR_PayrollWebhook_Test {
    private static Integer deliver(String body) {
        RestContext.request=new RestRequest(); RestContext.response=new RestResponse();
        if (body!=null) { RestContext.request.requestBody=Blob.valueOf(body); }
        HR_PayrollWebhook.receive(); return RestContext.response.statusCode;
    }
    @isTest static void requiresDedicatedIdentityAndIdempotentAuthenticCorrelation() {
        Assert.areEqual(403,deliver(null)); User actor=new User(Id=UserInfo.getUserId()); HR_TestDataFactory.grantPersona(actor,'HR_Webhook_PS');
        System.runAs(actor) {
            HR_Payroll_Receipt__c receipt=HR_TestDataFactory.payrollReceipt(); HR_IntegrationService.fixture=HR_TestDataFactory.activeProvider('StampProvider');
            Assert.areEqual(400,deliver(null)); Assert.areEqual(400,deliver('not-json'));
            Map<String,Object> data=new Map<String,Object>{'event'=>'evt-test','reference'=>'test-reference','receiptKey'=>receipt.HR_Key__c};
            Assert.areEqual(204,deliver(JSON.serialize(data))); Assert.areEqual(204,deliver(JSON.serialize(data)));
            data.put('reference','other-reference'); Assert.areEqual(400,deliver(JSON.serialize(data)));
            Assert.areEqual('test-reference',HR_PayrollData.receipt(receipt.Id,false).HR_Fiscal_UUID__c);
        }
    }
}