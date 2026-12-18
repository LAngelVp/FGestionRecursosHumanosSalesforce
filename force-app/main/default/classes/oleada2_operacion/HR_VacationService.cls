public with sharing class HR_VacationService {
    private static String cfg(String key) { return HR_ConfigService.getText(key); }

    private static HR_Vacation_Balance__c balance(Id employeeId, Date day, Boolean lockIt) {
        Map<String,Object> bindings = new Map<String,Object>{'key' => HR_Operations.key(employeeId, day.year())};
        List<SObject> rows = lockIt ? HR_DynamicSelector.lockRows('BalanceByKey', bindings) : HR_DynamicSelector.executeQuery('BalanceByKey', bindings);
        return rows.isEmpty() ? null : (HR_Vacation_Balance__c) rows[0];
    }

    private static HR_Vacation_Balance__c sufficient(Id employeeId, Date endDate, Decimal days, Boolean lockIt) {
        HR_Vacation_Balance__c account = balance(employeeId, endDate, lockIt);
        if (account == null || account.HR_Expiration_Date__c == null || account.HR_Expiration_Date__c < endDate ||
            account.HR_Available_Days__c == null || account.HR_Available_Days__c < days) { throw HR_Operations.problem(System.Label.HR_VAC_ERR_BALANCE); }
        return account;
    }

    @AuraEnabled(cacheable=true)
    public static Decimal available() {
        HR_Vacation_Balance__c current = balance(HR_Operations.identity().Id, Date.today(), false);
        return current == null || current.HR_Expiration_Date__c < Date.today() ? 0 : current.HR_Available_Days__c;
    }

    @AuraEnabled(cacheable=true)
    public static List<SObject> mine() {
        return HR_DynamicSelector.executeQuery('MyRequests', new Map<String,Object>{'employeeId' => HR_Operations.identity().Id});
    }

    @AuraEnabled(cacheable=true)
    public static List<SObject> inbox() {
        List<SObject> visible = HR_DynamicSelector.executeQuery('TeamRequests', new Map<String,Object>{'actor' => UserInfo.getUserId(), 'stage' => cfg('ManagerStage')});
        if (FeatureManagement.checkPermission('HR_Approve_Leave')) {
            visible.addAll(HR_DynamicSelector.executeQuery('HrRequests', new Map<String,Object>{'stage' => cfg('HrStage')}));
        }
        return visible;
    }

    @AuraEnabled
    public static Id request(Date startDate, Date endDate, String leaveType, String comments) {
        if (startDate == null || endDate == null || startDate < Date.today() || endDate < startDate || startDate.year() != endDate.year()
            || String.isBlank(leaveType)) { throw HR_Operations.problem(System.Label.HR_VAC_ERR_BALANCE); }
        HR_Employee__c employee = HR_Operations.identity();
        List<SObject> actors = HR_DynamicSelector.executeQuery('ActorManager', new Map<String,Object>{'actor' => UserInfo.getUserId()});
        if (actors.isEmpty() || ((User) actors[0]).ManagerId == null || ((User) actors[0]).ManagerId == UserInfo.getUserId()) {
            throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);
        }
        Integer days = startDate.daysBetween(endDate) + 1;
        if (leaveType == cfg('VacationKind')) { sufficient(employee.Id, endDate, days, false); }
        HR_Leave_Request__c entry = new HR_Leave_Request__c(HR_Employee__c = employee.Id, HR_Start_Date__c = startDate,
            HR_End_Date__c = endDate, HR_Leave_Type__c = leaveType, HR_Total_Days__c = days, HR_Comments__c = comments,
            HR_Approver__c = ((User) actors[0]).ManagerId, HR_Status__c = cfg('ManagerStage'));
        HR_Operations.save(entry, System.Label.HR_VAC_ERR_BALANCE); return entry.Id;
    }

    @AuraEnabled
    public static void decide(Id requestId, Boolean approve) {
        decideWithComment(requestId,approve,null);
    }

    @AuraEnabled(cacheable=true)
    public static List<SObject> balanceSummary() {
        return HR_DynamicSelector.executeQuery('EnterpriseBalance',new Map<String,Object>{'key'=>HR_Operations.key(HR_Operations.identity().Id,Date.today().year())});
    }

    @AuraEnabled
    public static void decideWithComment(Id requestId,Boolean approve,String comment) {
        List<SObject> rows = HR_DynamicSelector.lockRows('LeaveById', new Map<String,Object>{'requestId' => requestId});
        if (rows.isEmpty() || approve == null) { throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION); }
        HR_Leave_Request__c entry = (HR_Leave_Request__c) rows[0]; Id actor = UserInfo.getUserId();
        Boolean manager = entry.HR_Status__c == cfg('ManagerStage') && entry.HR_Approver__c == actor;
        Boolean hr = entry.HR_Status__c == cfg('HrStage') && entry.HR_Approver__c != actor && FeatureManagement.checkPermission('HR_Approve_Leave');
        if (entry.CreatedById == actor || (!manager && !hr)) { throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION); }
        String nextStage = !approve ? cfg('RejectedStage') : (manager ? cfg('HrStage') : cfg('ApprovedStage'));
        Savepoint checkpoint = Database.setSavepoint();
        try {
            if (hr && approve && entry.HR_Leave_Type__c == cfg('VacationKind')) {
                HR_Vacation_Balance__c account = sufficient(entry.HR_Employee__c, entry.HR_End_Date__c, entry.HR_Total_Days__c, true);
                HR_Operations.save(new HR_Vacation_Balance__c(Id = account.Id, HR_Taken_Days__c = account.HR_Taken_Days__c + entry.HR_Total_Days__c), System.Label.HR_VAC_ERR_BALANCE);
            }
            HR_Leave_Request__c change=new HR_Leave_Request__c(Id=entry.Id,HR_Status__c=nextStage);
            if (String.isNotBlank(comment)) {
                if (manager) { change.HR_Manager_Comment__c=comment.trim(); } else { change.HR_HR_Comment__c=comment.trim(); }
            }
            HR_Operations.save(change,System.Label.HR_APR_ERR_DECISION);
        } catch (Exception failure) {
            Database.rollback(checkpoint); throw failure;
        } finally { Database.releaseSavepoint(checkpoint); }
    }
}