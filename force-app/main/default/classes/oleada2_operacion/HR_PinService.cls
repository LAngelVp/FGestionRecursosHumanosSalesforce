public with sharing class HR_PinService implements HR_ITriggerHandler {
    private static Map<Id,String> resetting=new Map<Id,String>();
    private static Map<Id,String> routing=new Map<Id,String>();
    public static Boolean kioskLocked {get; private set;}
    private static Boolean employeeLocked;
    private static Integer allowedFailures;
    private static Id checking;
    private static Blob proof;
    private static Boolean accepted;

    private static String verifier(String pin) {
        String salt=EncodingUtil.convertToHex(Crypto.generateAesKey(128));
        return salt+':'+EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(salt+':'+pin)));
    }
    private static Blob indexKey(Boolean initialize) {
        HR_Kiosk_Secret__c secret=HR_Kiosk_Secret__c.getOrgDefaults();
        if(secret==null || secret.Id==null){
            if(!initialize){return null;}
            secret=new HR_Kiosk_Secret__c(SetupOwnerId=UserInfo.getOrganizationId(),HR_Material__c=EncodingUtil.convertToHex(Crypto.generateAesKey(256)));
            HR_PayrollData.write(new List<SObject>{secret},true);
        }
        if(String.isBlank(secret.HR_Material__c)){throw HR_Exception.invalidConfig();}
        return EncodingUtil.convertFromHex(secret.HR_Material__c);
    }
    private static String route(Blob secret,String pin){return EncodingUtil.convertToHex(Crypto.generateMac('HmacSHA256',Blob.valueOf(pin),secret));}
    public static String lookupReference(String pin){
        Blob secret=indexKey(false);
        if(secret==null || String.isBlank(pin) || pin.length()>HR_PayrollData.amount('PinMaxLength') || !Pattern.matches('[0-9]+',pin)){return null;}
        return route(secret,pin);
    }
    public static Boolean matchesVerifier(String stored,String pin){
        if(String.isBlank(stored) || !stored.contains(':') || pin==null){return false;}
        String salt=stored.substringBefore(':'),expected=stored.substringAfter(':');
        String actual=EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256',Blob.valueOf(salt+':'+pin)));
        if(actual.length()!=expected.length()){return false;}
        Integer difference=0;
        for(Integer index=0;index<actual.length();index++){difference=difference | (actual.charAt(index) ^ expected.charAt(index));}
        return difference==0;
    }
    @AuraEnabled public static void resetPin(Id employeeId,String pin) { reset(new Map<Id,String>{employeeId=>pin},false); }
    public static void resetDemo(Id employeeId,String pin) { reset(new Map<Id,String>{employeeId=>pin},true); }
    public static void resetDemoPins(Map<Id,String> pins){reset(pins,true);}
    private static void reset(Map<Id,String> pins,Boolean demo) {
        if (!FeatureManagement.checkPermission('HR_Manage_Enterprise') || pins==null || pins.isEmpty() || pins.containsKey(null)) {throw HR_Operations.problem(System.Label.HR_ASI_ERR_PIN);}
        Set<Id> ids=pins.keySet(); Integer maximum=HR_PayrollData.amount('PinMaxLength'),minimum=HR_PayrollData.amount('PinMinLength');
        for(String pin:pins.values()){if(String.isBlank(pin) || !Pattern.matches('[0-9]+',pin) || pin.length()>maximum || (!demo && pin.length()<minimum)){throw HR_Operations.problem(System.Label.HR_ASI_ERR_PIN);}}
        if(new Set<String>(pins.values()).size()!=pins.size()){throw HR_Operations.problem(System.Label.HR_ASI_ERR_DUP_PIN);}
        List<SObject> staff=HR_DynamicSelector.lockRows('PinResetBatch',new Map<String,Object>{'ids'=>ids});
        if (staff.size()!=ids.size()) {throw HR_Operations.problem(System.Label.HR_ASI_ERR_PIN);}
        Map<String,String> demoCodes=new Map<String,String>();Set<String> keys=new Set<String>();
        if(demo){List<String> values=(List<String>)JSON.deserialize(HR_ConfigService.getText('DemoPins'),List<String>.class);String prefix=HR_ConfigService.getText('DemoEmployeePrefix');for(Integer index=0;index<values.size();index++){demoCodes.put(prefix+String.valueOf(index+1).leftPad(2,'0'),values[index]);}}
        for(SObject row:staff){if(demo && demoCodes.get(((HR_Employee__c)row).HR_Employee_Code__c)!=pins.get(row.Id)){throw HR_Exception.invalidConfig();}keys.add(String.valueOf(row.Id));}
        Savepoint checkpoint=Database.setSavepoint();
        try {
            List<SObject> updates=new List<SObject>(),inserts=new List<SObject>(),controls=new List<SObject>(),evidence=new List<SObject>();
            List<SObject> existing=HR_DynamicSelector.lockRows('PinResetControls',new Map<String,Object>{'keys'=>keys});Map<Id,Id> byEmployee=new Map<Id,Id>();
            for(SObject row:existing){byEmployee.put(((HR_Pin_Control__c)row).HR_Employee__c,row.Id);}String action=HR_ConfigService.getText('AuditUpdate');
            Blob secret=indexKey(true);
            for(Id employeeId:ids){String pin=pins.get(employeeId);resetting.put(employeeId,verifier(pin));routing.put(employeeId,route(secret,pin));updates.add(new HR_Employee__c(Id=employeeId));
                if(byEmployee.containsKey(employeeId)){controls.add(new HR_Pin_Control__c(Id=byEmployee.get(employeeId)));}else{inserts.add(new HR_Pin_Control__c(HR_Employee__c=employeeId,HR_Key__c=String.valueOf(employeeId)));}
                evidence.add(new HR_Audit_Log__c(HR_Object_Name__c=HR_Employee__c.SObjectType.getDescribe().getName(),HR_Record_Id__c=String.valueOf(employeeId),HR_Action__c=action,HR_Field_Changes_JSON__c=JSON.serialize(new List<String>{HR_Employee__c.HR_Pin_Hash__c.getDescribe().getName()}),HR_Executed_By__c=UserInfo.getUserId(),HR_Timestamp__c=System.now()));}
            HR_PayrollData.write(updates,false);writeControls(inserts,true);writeControls(controls,false);HR_AuditService.append(evidence);
        } catch(Exception failure){Database.rollback(checkpoint);throw HR_Operations.problem(failure.getMessage()==System.Label.HR_ASI_ERR_DUP_PIN?System.Label.HR_ASI_ERR_DUP_PIN:System.Label.HR_ASI_ERR_PIN);}
        finally {resetting.clear();routing.clear();Database.releaseSavepoint(checkpoint);}
    }
    private static void writeControls(List<SObject> rows,Boolean inserting){
        if(rows.isEmpty()){return;}
        List<Database.SaveResult> results=inserting?Database.insert(rows,false,AccessLevel.USER_MODE):Database.update(rows,false,AccessLevel.USER_MODE);
        for(Database.SaveResult result:results){if(!result.isSuccess()){for(Database.Error issue:result.getErrors()){if(issue.getStatusCode()==StatusCode.DUPLICATE_VALUE){throw HR_Operations.problem(System.Label.HR_ASI_ERR_DUP_PIN);}}throw HR_Operations.problem(System.Label.HR_ASI_ERR_PIN);}}
    }
    public static Boolean demoRoutesMatch(Map<Id,String> pins){
        return demoRouteIssue(pins)==null;
    }
    public static String demoRouteIssue(Map<Id,String> pins){
        if(!FeatureManagement.checkPermission('HR_Manage_Enterprise') || pins==null || pins.isEmpty()){return 'PIN_CONFIG';}
        Blob secret=indexKey(false);if(secret==null){return 'PIN_KEY_MISSING';}Map<String,Id> expected=new Map<String,Id>();
        for(Id employee:pins.keySet()){expected.put(route(secret,pins.get(employee)),employee);}
        List<SObject> rows=HR_DynamicSelector.executeQuery('DemoRouteCheck',new Map<String,Object>{'routes'=>expected.keySet()});
        for(SObject row:rows){HR_Pin_Control__c control=(HR_Pin_Control__c)row;if(expected.get(control.HR_Route__c)!=control.HR_Employee__c){return 'PIN_OWNER_MISMATCH';}}
        if(rows.size()==pins.size()){return null;}Set<String> keys=new Set<String>();for(Id employee:pins.keySet()){keys.add(String.valueOf(employee));}
        List<SObject> controls=HR_DynamicSelector.executeQuery('PinResetControls',new Map<String,Object>{'keys'=>keys});return controls.size()==pins.size()?'PIN_ROUTE_MISMATCH':'PIN_CONTROLS_MISSING';
    }
    public static HR_Employee__c identify(String pin){return identifyAt(pin,null);}
    public static HR_Employee__c identifyAt(String pin,String nation){
        if(!FeatureManagement.checkPermission('HR_Run_Kiosk')){throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);}
        kioskLocked=false;employeeLocked=false;String gate=String.valueOf(UserInfo.getUserId());
        if(HR_DynamicSelector.lockRows('KioskGate',new Map<String,Object>{'gate'=>gate}).isEmpty()){HR_Operations.save(new HR_Kiosk_Attempt__c(HR_Gate__c=gate),System.Label.HR_ASI_ERR_LOCKED);}
        Integer maximum=HR_PolicyService.policy('PolicyTimes',nation).HR_Max_Pin_Failures__c.intValue();if(maximum>HR_Query_Config__mdt.getInstance('KioskDenials').Query_Limit__c){throw HR_Exception.invalidConfig();}
        List<SObject> denials=HR_DynamicSelector.executeQuery('KioskDenials',new Map<String,Object>{'actor'=>UserInfo.getUserId(),'since'=>System.now().addMinutes(-HR_PayrollData.amount('PinWaitMinutes')),'empty'=>null});
        for(SObject denial:denials){if(((HR_Kiosk_Attempt__c)denial).HR_Blocked__c){kioskLocked=true;return null;}}
        if(denials.size()>=maximum){kioskLocked=true;return null;}
        HR_Employee__c person=resolvePin(pin,maximum);if(person!=null){return person;}
        Boolean throttle=denials.size()+1>=maximum;HR_Operations.save(new HR_Kiosk_Attempt__c(HR_Blocked__c=throttle),System.Label.HR_ASI_ERR_PIN);kioskLocked=throttle || employeeLocked;return null;
    }
    private static HR_Employee__c resolvePin(String pin,Integer maximum){
        String reference=lookupReference(pin);
        if(reference!=null){
            List<SObject> hits=HR_DynamicSelector.lockRows('PinRoutes',new Map<String,Object>{'routes'=>new Set<String>{reference}});
            if(!hits.isEmpty() && hits.size()==1 && verifyControl(hits[0].Id,pin,maximum)){
                List<SObject> staff=HR_DynamicSelector.executeQuery('KioskEmployee',new Map<String,Object>{'employee'=>((HR_Pin_Control__c)hits[0]).HR_Employee__c,'active'=>HR_ConfigService.getText('ActiveEmployee')});
                if(!staff.isEmpty()){return (HR_Employee__c)staff[0];}
            }
        }
        return null;
    }
    public static void protectEmployee(HR_Employee__c current,HR_Employee__c previous) {
        if (current.Id!=null && resetting.containsKey(current.Id)) {current.HR_Pin_Hash__c=resetting.get(current.Id);}
        else if (current.HR_Pin_Hash__c!=(previous==null?null:previous.HR_Pin_Hash__c)) {current.addError(System.Label.HR_ASI_ERR_PIN);}
    }
    public static Boolean verify(Id employeeId,String pin) {
        if (employeeId==null) {return false;}
        List<SObject> controls=HR_DynamicSelector.lockRows('PinControl',new Map<String,Object>{'key'=>String.valueOf(employeeId)});
        if (controls.isEmpty()) {return false;}
        List<SObject> staff=HR_DynamicSelector.executeQuery('ApprovalOrg',new Map<String,Object>{'ids'=>new Set<Id>{employeeId}});if(staff.isEmpty()){return false;}return verifyControl(controls[0].Id,pin,HR_PolicyService.policy('PolicyTimes',HR_PolicyService.siteCountry(((HR_Employee__c)staff[0]).HR_Branch__c)).HR_Max_Pin_Failures__c.intValue());
    }
    private static Boolean verifyControl(Id controlId,String pin,Integer maximum){allowedFailures=maximum;
        try {checking=controlId;proof=Blob.valueOf(pin!=null && pin.length()<=HR_PayrollData.amount('PinMaxLength')?pin:'');accepted=false;employeeLocked=false;
            HR_Operations.save(new HR_Pin_Control__c(Id=checking),System.Label.HR_ASI_ERR_PIN);return accepted;
        } finally {checking=null;proof=null;accepted=false;allowedFailures=null;}
    }
    public void execute(Map<String,Object> context){handle((System.TriggerOperation)context.get('operation'),(List<SObject>)context.get('newRows'),(List<SObject>)context.get('oldRows'));}
    public void handle(System.TriggerOperation operation,List<SObject> newRows,List<SObject> oldRows){
        List<SObject> rows=newRows==null?oldRows:newRows;
        for(SObject row:rows){HR_Pin_Control__c control=(HR_Pin_Control__c)row;
            if(operation==System.TriggerOperation.BEFORE_DELETE){control.addError(System.Label.HR_ASI_ERR_PIN);continue;}
            if(resetting.containsKey(control.HR_Employee__c)){control.HR_Route__c=routing.get(control.HR_Employee__c);control.HR_Failures__c=0;control.HR_Locked_Until__c=null;continue;}
            if(checking==null || checking!=control.Id || operation!=System.TriggerOperation.BEFORE_UPDATE){control.addError(System.Label.HR_ASI_ERR_PIN);continue;}
            Datetime nowValue=System.now();if(control.HR_Locked_Until__c!=null && control.HR_Locked_Until__c>nowValue){employeeLocked=true;continue;}
            Decimal failures=control.HR_Failures__c==null || control.HR_Locked_Until__c!=null?0:control.HR_Failures__c;control.HR_Locked_Until__c=null;
            accepted=matchesVerifier(control.HR_Verifier_Internal__c,proof.toString());
            control.HR_Failures__c=accepted?0:failures+1;
            if(!accepted && control.HR_Failures__c>=allowedFailures) {control.HR_Locked_Until__c=nowValue.addMinutes(HR_PayrollData.amount('PinWaitMinutes'));}
        }
    }
}