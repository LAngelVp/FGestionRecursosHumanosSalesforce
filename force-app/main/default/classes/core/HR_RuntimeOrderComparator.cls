public with sharing class HR_RuntimeOrderComparator implements Comparator<HR_Runtime_Handler__mdt> {
    public Integer compare(HR_Runtime_Handler__mdt left, HR_Runtime_Handler__mdt right) {
        if (left.Execution_Order__c == right.Execution_Order__c) {
            return left.DeveloperName.compareTo(right.DeveloperName);
        }
        return left.Execution_Order__c < right.Execution_Order__c ? -1 : 1;
    }
}