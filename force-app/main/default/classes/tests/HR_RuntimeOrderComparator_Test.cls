@isTest
private with sharing class HR_RuntimeOrderComparator_Test {
    @isTest static void sortsByPriorityThenStableKey() {
        HR_Runtime_Handler__mdt first = HR_TestDataFactory.handler('Zulu', 'sample', 1, HR_TestDataFactory.class);
        HR_Runtime_Handler__mdt second = HR_TestDataFactory.handler('Alpha', 'sample', 2, HR_TestDataFactory.class);
        HR_Runtime_Handler__mdt third = HR_TestDataFactory.handler('Bravo', 'sample', 2, HR_TestDataFactory.class);
        HR_RuntimeOrderComparator ordering = new HR_RuntimeOrderComparator();
        Assert.isTrue(ordering.compare(first, third) < 0);
        Assert.isTrue(ordering.compare(third, first) > 0);
        Assert.areEqual(0, ordering.compare(second, second));
        List<HR_Runtime_Handler__mdt> entries = new List<HR_Runtime_Handler__mdt>{third, second, first};
        entries.sort(ordering);
        Assert.areEqual(new List<HR_Runtime_Handler__mdt>{first, second, third}, entries);
    }
}