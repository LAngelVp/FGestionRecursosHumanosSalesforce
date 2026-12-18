public with sharing class HR_IntegrationService {
    @TestVisible private static HR_Integration_Config__mdt fixture;
    public static HR_Integration_Config__mdt provider(String key) {
        HR_Integration_Config__mdt config=fixture==null?HR_Integration_Config__mdt.getInstance(key):fixture;
        if (config==null || !config.Is_Active__c || config.Provider_Key__c!=key || String.isBlank(config.Named_Credential__c) ||
            !Pattern.matches('[A-Za-z][A-Za-z0-9_]*',config.Named_Credential__c) || config.Endpoint_Path__c==null ||
            !Pattern.matches('/[A-Za-z0-9_/-]+',config.Endpoint_Path__c) || config.Endpoint_Path__c.contains('//') ||
            config.Timeout_Ms__c==null || config.Timeout_Ms__c<=0 || config.Batch_Size__c==null || config.Batch_Size__c<1) {
            throw new HR_Exception(System.Label.HR_INT_ERR_PROVIDER);
        }
        return config;
    }
    public static HttpResponse send(String key,HR_Payroll_Receipt__c receipt) {
        HR_Integration_Config__mdt config=provider(key); HttpRequest request=new HttpRequest();
        request.setEndpoint('callout:'+config.Named_Credential__c+config.Endpoint_Path__c); request.setMethod(config.Http_Method__c);
        request.setTimeout(config.Timeout_Ms__c.intValue()); request.setHeader('Content-Type','application/json');
        request.setHeader('Idempotency-Key',key+':'+receipt.HR_Key__c);
        request.setBody(JSON.serialize(new Map<String,Object>{'receiptKey'=>receipt.HR_Key__c,'net'=>receipt.HR_Net_Pay__c}));
        Map<String,Object> context=new Map<String,Object>{'request'=>request,'providerClass'=>config.Apex_Provider_Class__c};
        HR_RuntimeDispatcher.dispatch('PAYROLL.TRANSPORT',context); HttpResponse response=(HttpResponse)context.get('response');
        if (response==null) { throw new HR_Exception(System.Label.HR_INT_ERR_PROVIDER); } return response;
    }
    public static String reference(String input) {
        if (input==null || !Pattern.matches('[A-Za-z0-9][A-Za-z0-9_-]{0,79}',input)) { throw new HR_Exception(System.Label.HR_INT_ERR_PROVIDER); }
        return input;
    }
    public static HR_Integration_Log__c log(String providerKey,String direction,String eventKey,Id related,Integer status,Boolean ok) {
        return new HR_Integration_Log__c(HR_Provider_Key__c=providerKey,HR_Direction__c=HR_PayrollData.text(direction),HR_Event_Key__c=eventKey,
            HR_Related_Record_Id__c=String.valueOf(related),HR_Status_Code__c=status,HR_Success__c=ok);
    }
}