public with sharing class HR_VacationService {
    private static String cfg(String key) { return HR_ConfigService.getText(key); }
    public static Decimal entitlement(List<HR_Vacation_Policy_Rule__c> bands,Integer years){
        Decimal days;if(bands!=null){for(HR_Vacation_Policy_Rule__c band:bands){if(band.HR_Min_Years__c<=years && years<=band.HR_Max_Years__c){if(days!=null){throw HR_Exception.invalidConfig();}days=band.HR_Entitled_Days__c;}}}
        if(days==null || days<=0){throw HR_Exception.invalidConfig();}return days;
    }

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
        List<SObject> result=HR_DynamicSelector.executeQuery('MyRequests', new Map<String,Object>{'employeeId' => HR_Operations.identity().Id});
        Set<Id> seen=new Map<Id,SObject>(result).keySet();List<SObject> submitted=HR_DynamicSelector.executeQuery('LeaveSubmitted',new Map<String,Object>{'actor'=>UserInfo.getUserId()});
        for(SObject item:submitted){if(!seen.contains(item.Id)){result.add(item);}}return result;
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
        return requestVerified(null,null,startDate,endDate,leaveType,comments);
    }
    @AuraEnabled(cacheable=true) public static List<SObject> beneficiaries(){
        HR_Employee__c self=HR_Operations.identity();List<SObject> result=new List<SObject>{self};
        if(!FeatureManagement.checkPermission('HR_Delegate_Leave')){return result;}
        List<SObject> visible=HR_PayrollData.window('TeamGraph',null);Map<Id,List<SObject>> children=new Map<Id,List<SObject>>();
        for(SObject row:visible){Id parent=((HR_Employee__c)row).HR_Manager__c;if(parent!=null){if(!children.containsKey(parent)){children.put(parent,new List<SObject>());}children.get(parent).add(row);}}
        Set<Id> seen=new Set<Id>{self.Id},frontier=new Set<Id>{self.Id};Integer depth=0,limitDepth=HR_PayrollData.amount('MaxHierarchyDepth');
        while(!frontier.isEmpty()){Set<Id> next=new Set<Id>();for(Id parent:frontier){if(children.containsKey(parent)){for(SObject child:children.get(parent)){
            if(depth>=limitDepth || !seen.add(child.Id)){throw HR_Operations.problem(System.Label.HR_VAC_ERR_TEAM);}next.add(child.Id);result.add(child);}}}frontier=next;depth++;}
        return result;
    }
    @AuraEnabled public static Id requestVerified(Id employeeId,String pin,Date startDate,Date endDate,String leaveType,String comments){
        return requestWithProof(employeeId,pin,startDate,endDate,leaveType,comments,null,null,null);
    }
    @AuraEnabled public static Id requestWithProof(Id employeeId,String pin,Date startDate,Date endDate,String leaveType,String comments,String folio,String fileName,String fileData){
        if (startDate == null || endDate == null || startDate < Date.today() || endDate < startDate || startDate.year() != endDate.year()
            || String.isBlank(leaveType)) { throw HR_Operations.problem(System.Label.HR_VAC_ERR_BALANCE); }
        HR_Employee__c self=HR_Operations.identity();HR_Employee__c employee=self;Boolean delegated=employeeId!=null && employeeId!=self.Id;
        if(delegated){Map<Id,SObject> allowed=new Map<Id,SObject>(beneficiaries());if(!allowed.containsKey(employeeId)){throw HR_Operations.problem(System.Label.HR_VAC_ERR_TEAM);}employee=(HR_Employee__c)allowed.get(employeeId);}
        List<SObject> actors = HR_DynamicSelector.executeQuery('ActorManager', new Map<String,Object>{'actor' => UserInfo.getUserId()});
        if (actors.isEmpty() || (((User)actors[0]).ManagerId==null && !FeatureManagement.checkPermission('HR_Delegate_Leave')) || ((User) actors[0]).ManagerId == UserInfo.getUserId()) {
            throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);
        }
        Integer days = startDate.daysBetween(endDate) + 1;
        if (leaveType == cfg('VacationKind')) {List<SObject> location=HR_DynamicSelector.executeQuery('ApprovalOrg',new Map<String,Object>{'ids'=>new Set<Id>{employee.Id}});if(location.isEmpty()){throw HR_Operations.problem(System.Label.HR_VAC_ERR_TEAM);}days=HR_CommercialAttendance.vacationDays(startDate,endDate,((HR_Employee__c)location[0]).HR_Branch__c);if(days<=0){throw HR_Operations.problem(System.Label.HR_VAC_ERR_BALANCE);}sufficient(employee.Id, endDate, days, false); }
        if(!HR_PinService.verify(employee.Id,pin)){return null;}
        Id approver=((User)actors[0]).ManagerId;
        HR_Leave_Request__c entry = new HR_Leave_Request__c(HR_Employee__c = employee.Id, HR_Start_Date__c = startDate,
            HR_End_Date__c = endDate, HR_Leave_Type__c = leaveType, HR_Total_Days__c = days, HR_Comments__c = comments,
            HR_Requested_By__c=UserInfo.getUserId(),HR_Verified_By_PIN__c=true,HR_PIN_Verified_At__c=System.now(),HR_Approver__c=approver,HR_Status__c=cfg(approver==null?'HrStage':'ManagerStage'));
        if(String.isNotBlank(folio)){if(leaveType!=(String)HR_CommercialPayroll.defaults().get('medical') || folio.length()>HR_Leave_Request__c.HR_Medical_Folio__c.getDescribe().getLength()){throw HR_Operations.problem(System.Label.HR_VAC_ERR_BALANCE);}entry.HR_Medical_Folio__c=folio.trim();}
        Blob attachment;if(fileName!=null || fileData!=null){attachment=HR_EmployeeFiles.validated(fileName,fileData,false,false);}
        Savepoint checkpoint=Database.setSavepoint();try{HR_Operations.save(entry,System.Label.HR_VAC_ERR_BALANCE);if(attachment!=null){HR_PayrollData.write(new List<SObject>{new ContentVersion(Title=fileName,PathOnClient=fileName,VersionData=attachment,FirstPublishLocationId=entry.Id,SharingPrivacy='P')},true);}HR_PayrollData.evidence(entry,'AuditCreate');return entry.Id;}catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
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
            if(manager){change.HR_Manager_Decided_By__c=actor;}else{change.HR_HR_Decided_By__c=actor;}
            if(hr && approve){
                List<SObject> types=HR_DynamicSelector.executeQuery('LeaveNotification',new Map<String,Object>{'key'=>'HR_Leave_Approved'});
                if(types.isEmpty()){throw HR_Exception.invalidConfig();}Messaging.CustomNotification notice=new Messaging.CustomNotification();
                notice.setNotificationTypeId(types[0].Id);notice.setTargetId(entry.Id);notice.setTitle(System.Label.HR_VAC_HDR_PDF);notice.setBody(System.Label.HR_VAC_MSG_APPROVED);
                notice.send(new Set<String>{String.valueOf(entry.HR_Requested_By__c==null?entry.CreatedById:entry.HR_Requested_By__c)});change.HR_Notification_Sent__c=true;
            }
            if (String.isNotBlank(comment)) {
                if (manager) { change.HR_Manager_Comment__c=comment.trim(); } else { change.HR_HR_Comment__c=comment.trim(); }
            }
            HR_Operations.save(change,System.Label.HR_APR_ERR_DECISION);
        } catch (Exception failure) {
            Database.rollback(checkpoint); throw failure;
        } finally { Database.releaseSavepoint(checkpoint); }
    }
}