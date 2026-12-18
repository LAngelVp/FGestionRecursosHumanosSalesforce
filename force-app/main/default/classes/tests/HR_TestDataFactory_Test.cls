@isTest
private with sharing class HR_TestDataFactory_Test {
    private with sharing class CalculatorProbe implements HR_IPayrollCalculator {
        public Decimal calculate(Decimal taxableBase, HR_Payroll_Rule__mdt rule) {
            return taxableBase + rule.Fixed_Fee__c;
        }

        public void execute(Map<String,Object> context) {
            context.put('result', calculate((Decimal) context.get('base'), (HR_Payroll_Rule__mdt) context.get('rule')));
        }
    }

    private with sharing class EchoTransport implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setBody(request.getBody());
            return response;
        }
    }

    private with sharing class ProviderProbe implements HR_IIntegrationProvider {
        private HttpCalloutMock transport = new EchoTransport();

        public HttpResponse send(HttpRequest request) {
            return transport.respond(request);
        }

        public void execute(Map<String,Object> context) {
            context.put('response', send((HttpRequest) context.get('request')));
        }
    }

    @isTest static void specializedContractsComposeWithRuntime() {
        Map<String,Object> context = new Map<String,Object>{'base' => Decimal.valueOf('9'), 'rule' => HR_TestDataFactory.sampleRule(1)};
        HttpRequest request = new HttpRequest();
        request.setBody('sample');
        context.put('request', request);
        List<HR_IRuntimeHandler> chain = new List<HR_IRuntimeHandler>{new CalculatorProbe(), new ProviderProbe()};
        for (HR_IRuntimeHandler step : chain) {
            step.execute(context);
        }
        Assert.areEqual(Decimal.valueOf('10'), (Decimal) context.get('result'));
        Assert.areEqual(request.getBody(), ((HttpResponse) context.get('response')).getBody());
    }

    @isTest static void producesDistinctUnsavedRowsAndActivePlans() {
        List<SObject> rows = HR_TestDataFactory.accounts(HR_TestDataFactory.BULK_SIZE);
        Set<String> names = new Set<String>();
        for (SObject entry : rows) {
            Assert.isNull(entry.Id);
            names.add((String) entry.get(Account.Name));
        }
        Assert.areEqual(HR_TestDataFactory.BULK_SIZE, names.size());
        HR_Query_Config__mdt plan = HR_TestDataFactory.accountPlan();
        Assert.isTrue(plan.Is_Active__c);
        Assert.areEqual(Account.SObjectType.getDescribe().getName(), plan.Object_API_Name__c);
        HR_Runtime_Handler__mdt handler = HR_TestDataFactory.handler('Probe', 'TEST', 1, HR_TestDataFactory.class);
        Assert.areEqual('TEST', handler.Event_Key__c);
        Assert.areEqual(HR_TestDataFactory.class.getName(), handler.Apex_Class_Name__c);
        Assert.isNull(handler.Id);
    }
}