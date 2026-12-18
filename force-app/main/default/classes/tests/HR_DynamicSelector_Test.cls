@isTest
private with sharing class HR_DynamicSelector_Test {
    @isTest static void bindsFiltersOrdersAndLimitsBulkRows() {
        List<SObject> accounts = HR_TestDataFactory.accounts(HR_TestDataFactory.BULK_SIZE);
        accounts[0].put(Account.Name, 'HR-Alpha');
        accounts[1].put(Account.Name, 'HR-Zulu');
        List<Database.SaveResult> results = Database.insert(accounts, false, AccessLevel.USER_MODE);
        for (Database.SaveResult result : results) {
            Assert.isTrue(result.isSuccess());
        }
        HR_Query_Config__mdt plan = HR_TestDataFactory.accountPlan();
        plan.Query_Limit__c = null;
        Assert.areEqual(Math.min(accounts.size(), HR_ConfigService.getDefaultQueryLimit()), HR_DynamicSelector.executePlan(plan, null).size());
        String nameField = Account.Name.getDescribe().getName();
        String idField = Account.Id.getDescribe().getName();
        plan.Where_Clause__c = nameField + ' LIKE :prefix AND ' + idField + ' IN :ids';
        plan.Order_By__c = nameField + ' DESC,' + idField;
        plan.Query_Limit__c = 1;
        Set<Id> ids = new Set<Id>{accounts[0].Id, accounts[1].Id};
        Map<String,Object> bindings = new Map<String,Object>{'prefix' => 'HR-%', 'ids' => ids};
        List<SObject> found = HR_DynamicSelector.executePlan(plan, bindings);
        Assert.areEqual(1, found.size());
        Assert.isFalse(found.isEmpty());
        Assert.areEqual(accounts[1].Id, found[0].Id);
        bindings.put('prefix', 'NoMatchingName');
        Assert.isTrue(HR_DynamicSelector.executePlan(plan, bindings).isEmpty());
    }

    @isTest static void enforcesUserModeForMinimalProfile() {
        User actor = HR_TestDataFactory.minimumUser();
        System.runAs(actor) {
            List<SObject> own = HR_DynamicSelector.executeQuery('CurrentUserById', new Map<String,Object>{'userId' => actor.Id});
            Assert.isFalse(own.isEmpty());
            Assert.areEqual(actor.Id, own[0].Id);
            Assert.isFalse(Account.SObjectType.getDescribe().isAccessible());
            rejected(HR_TestDataFactory.accountPlan(), System.Label.HR_GEN_ERR_INVALID_OBJECT);
        }
    }

    @isTest static void rejectsInvalidPlansBeforeExecuting() {
        Integer beforeCount = Limits.getQueries();
        HR_Query_Config__mdt plan = HR_TestDataFactory.accountPlan();
        rejected(null, System.Label.HR_GEN_ERR_QUERY_NOT_FOUND);
        plan.Is_Active__c = false;
        rejected(plan, System.Label.HR_GEN_ERR_QUERY_NOT_FOUND);
        plan.Is_Active__c = true;
        plan.Object_API_Name__c = 'MissingObject';
        rejected(plan, System.Label.HR_GEN_ERR_INVALID_OBJECT);
        plan = HR_TestDataFactory.accountPlan();
        for (String projection : new List<String>{null, 'MissingField', 'Id,', 'X'.repeat(255)}) {
            plan.Fields_CSV__c = projection;
            rejected(plan, System.Label.HR_GEN_ERR_INVALID_QUERY);
        }
        plan = HR_TestDataFactory.accountPlan();
        for (String predicate : new List<String>{'Id = :missing', 'MissingOperator', 'X'.repeat(255)}) {
            plan.Where_Clause__c = predicate;
            rejected(plan, System.Label.HR_GEN_ERR_INVALID_QUERY);
        }
        plan.Where_Clause__c = null;
        for (String ordering : new List<String>{'MissingField', 'Id INVALID', 'Id,'}) {
            plan.Order_By__c = ordering;
            rejected(plan, System.Label.HR_GEN_ERR_INVALID_QUERY);
        }
        Assert.areEqual(beforeCount, Limits.getQueries());
    }

    private static void rejected(HR_Query_Config__mdt plan, String expected) {
        try {
            HR_DynamicSelector.executePlan(plan, null);
            Assert.fail();
        } catch (HR_Exception failure) {
            Assert.areEqual(expected, failure.getMessage());
        }
    }
}