public with sharing class HR_PayrollTransport implements HR_IIntegrationProvider {
    public HttpResponse send(HttpRequest request) { return new Http().send(request); }
    public void execute(Map<String,Object> context) {
        if (context.get('providerClass')!=HR_PayrollTransport.class.getName()) { throw HR_Exception.invalidConfig(); }
        context.put('response',send((HttpRequest)context.get('request')));
    }
}