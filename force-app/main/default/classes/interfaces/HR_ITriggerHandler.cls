public interface HR_ITriggerHandler extends HR_IRuntimeHandler {
    void handle(System.TriggerOperation operation, List<SObject> newRows, List<SObject> oldRows);
}