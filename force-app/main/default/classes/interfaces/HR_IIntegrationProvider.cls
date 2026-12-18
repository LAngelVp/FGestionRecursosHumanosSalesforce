public interface HR_IIntegrationProvider extends HR_IRuntimeHandler {
    HttpResponse send(HttpRequest request);
}