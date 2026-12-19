public without sharing class HR_TabletGateway {
    private static SObject pendingWrite;
    private static System.TriggerOperation pendingOperation;
    @TestVisible private static Datetime testClock;

    public static Boolean consumeWrite(System.TriggerOperation operation, SObject row) {
        if (pendingWrite == null || operation != pendingOperation || row.getSObjectType() != pendingWrite.getSObjectType() || row.Id != pendingWrite.Id) { return false; }
        for (String field : pendingWrite.getPopulatedFieldsAsMap().keySet()) {
            if (row.get(field) != pendingWrite.get(field)) { return false; }
        }
        pendingWrite = null;
        return true;
    }

    private static Map<String,Object> response(Boolean ok, String branch, String employee, String eventLabel, String timeLabel, String error) {
        return new Map<String,Object>{'ok'=>ok,'branchName'=>branch,'employeeName'=>employee,'eventLabel'=>eventLabel,'timeLabel'=>timeLabel,'error'=>error};
    }
    private static Map<String,Object> denied(String reason) { return response(false,null,null,null,null,reason); }
    private static Integer bound() { return HR_ConfigService.queryLimit(HR_Query_Config__mdt.getInstance('KioskDay').Query_Limit__c); }
    private static Boolean validToken(String token) {
        return token != null && token.length()==2*Integer.valueOf(HR_ConfigService.getText('TabletTokenBytes')) && Pattern.matches('[a-f0-9]+',token);
    }

    public static Map<String,Object> pair(String token) {
        try {
            if (!validToken(token)) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
            String digest=HR_KioskDevices.digest(token); Integer rowLimit=bound();
            List<HR_Kiosk_Device__c> devices=[SELECT HR_Branch__r.Name FROM HR_Kiosk_Device__c WHERE HR_Token_Hash__c=:digest AND HR_Is_Active__c=true AND HR_Branch__r.HR_Is_Active__c=true WITH SYSTEM_MODE LIMIT :rowLimit];
            if (devices.isEmpty()) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
            return response(true,devices[0].HR_Branch__r.Name,null,null,null,null);
        } catch (Exception failure) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
    }

    public static Map<String,Object> punch(String token,String pin,Decimal lat,Decimal lon) {
        Savepoint checkpoint;
        try {
            if (!validToken(token)) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
            String digest=HR_KioskDevices.digest(token); Integer rowLimit=bound();
            List<HR_Kiosk_Device__c> devices=[SELECT Id,HR_Branch__c,HR_Failures__c,HR_Locked_Until__c,HR_Last_Seen__c FROM HR_Kiosk_Device__c WHERE HR_Token_Hash__c=:digest AND HR_Is_Active__c=true WITH SYSTEM_MODE LIMIT :rowLimit FOR UPDATE];
            if (devices.isEmpty() || devices[0].HR_Branch__c==null) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
            HR_Kiosk_Device__c device=devices[0]; Datetime stamp=testClock==null?System.now():testClock;
            if (device.HR_Locked_Until__c!=null && device.HR_Locked_Until__c>stamp) { return denied(System.Label.HR_ASI_ERR_LOCKED); }
            List<HR_Branch__c> sites=[SELECT Id,Name,HR_Country__c,HR_Timezone__c,HR_Geo_Location__Latitude__s,HR_Geo_Location__Longitude__s,HR_Geofence_Radius_Meters__c FROM HR_Branch__c WHERE Id=:device.HR_Branch__c AND HR_Is_Active__c=true WITH SYSTEM_MODE LIMIT :rowLimit];
            if (sites.isEmpty()) { return denied(System.Label.HR_ASI_ERR_DEVICE); }
            HR_Branch__c site=sites[0]; HR_Policy_Config__c policy=policyFor(site.HR_Country__c,rowLimit);
            if (!inside(site,policy,lat,lon)) { return denied(System.Label.HR_ASI_ERR_GEO); }
            HR_Employee__c employee=identity(pin,site.Id,rowLimit,stamp);
            checkpoint=Database.setSavepoint();
            if (employee==null) {
                Integer failures=(device.HR_Locked_Until__c!=null || device.HR_Failures__c==null?0:device.HR_Failures__c.intValue())+1;
                Boolean locked=failures>=policy.HR_Max_Pin_Failures__c;
                updateDevice(device,stamp,failures,locked?stamp.addMinutes(HR_PayrollData.amount('PinWaitMinutes')):null);
                if (locked) { audit(device,device.Id,'AuditUpdate',stamp); }
                return denied(locked?System.Label.HR_ASI_ERR_LOCKED:System.Label.HR_ASI_ERR_PIN);
            }
            List<HR_Shift__c> shifts=[SELECT HR_Start_Time__c,HR_End_Time__c,HR_Work_Days__c,HR_Tolerance_Minutes__c FROM HR_Shift__c WHERE Id=:employee.HR_Shift__c WITH SYSTEM_MODE LIMIT :rowLimit];
            if (shifts.isEmpty()) { return denied(System.Label.HR_ASI_ERR_MARK); }
            HR_Attendance_Log__c opening=HR_AttendanceService.opening(employee,site,shifts[0],policy,lat,lon,stamp);
            List<HR_Attendance_Log__c> days=[SELECT Id,HR_Check_In__c,HR_Lunch_Out__c,HR_Lunch_In__c,HR_Check_Out__c FROM HR_Attendance_Log__c WHERE HR_Key__c=:opening.HR_Key__c AND HR_Employee__c=:employee.Id WITH SYSTEM_MODE LIMIT :rowLimit FOR UPDATE];
            HR_AttendanceService.Transition next=HR_AttendanceService.transition(opening,days.isEmpty()?null:days[0],shifts[0],policy,stamp,true);
            Boolean inserting=next.mark.Id==null;
            pendingWrite=next.mark; pendingOperation=inserting?System.TriggerOperation.BEFORE_INSERT:System.TriggerOperation.BEFORE_UPDATE;
            if (inserting) { Database.insert(new List<HR_Attendance_Log__c>{next.mark},true,AccessLevel.SYSTEM_MODE); }
            else { Database.update(new List<HR_Attendance_Log__c>{next.mark},true,AccessLevel.SYSTEM_MODE); }
            updateDevice(device,stamp,0,null);
            audit(next.mark,device.Id,inserting?'AuditCreate':'AuditUpdate',stamp);
            String zone=String.isBlank(site.HR_Timezone__c)?UserInfo.getTimeZone().getID():site.HR_Timezone__c;
            return response(true,site.Name,String.join(new List<String>{employee.HR_First_Name__c,employee.HR_Last_Name__c},' ').trim(),next.label,stamp.format(HR_ConfigService.getText('TabletTimeFormat'),zone),null);
        } catch (Exception failure) {
            if (checkpoint!=null) { Database.rollback(checkpoint); }
            if (failure instanceof AuraHandledException && failure.getMessage()==System.Label.HR_ASI_ERR_CLOSED) { return denied(System.Label.HR_ASI_ERR_CLOSED); }
            return denied(System.Label.HR_ASI_ERR_DEVICE);
        } finally { pendingWrite=null;pendingOperation=null;if(checkpoint!=null){Database.releaseSavepoint(checkpoint);} }
    }

    private static HR_Policy_Config__c policyFor(String nation,Integer rowLimit) {
        String scope=HR_PolicyService.key(nation);
        List<HR_Policy_Config__c> rows=[SELECT HR_Geo_Enabled__c,HR_Max_Pin_Failures__c,HR_Max_Lunch_Minutes__c,HR_Tolerance_Minutes__c,HR_Absence_Cutoff_Minutes__c FROM HR_Policy_Config__c WHERE HR_Key__c=:scope WITH SYSTEM_MODE LIMIT :rowLimit];
        return rows.isEmpty()?HR_PolicyService.defaults(nation):rows[0];
    }
    private static Boolean inside(HR_Branch__c site,HR_Policy_Config__c policy,Decimal lat,Decimal lon) {
        if ((lat==null)!=(lon==null) || (lat!=null && (lat.abs()>90 || lon.abs()>180))) { return false; }
        if (policy.HR_Geo_Enabled__c!=true) { return true; }
        return lat!=null && site.HR_Geo_Location__Latitude__s!=null && site.HR_Geo_Location__Longitude__s!=null && site.HR_Geofence_Radius_Meters__c>0 && HR_Geofence.distance(lat,lon,site.HR_Geo_Location__Latitude__s,site.HR_Geo_Location__Longitude__s)<=site.HR_Geofence_Radius_Meters__c;
    }
    private static HR_Employee__c identity(String pin,Id siteId,Integer rowLimit,Datetime stamp) {
        String reference=HR_PinService.lookupReference(pin); if (reference==null) { return null; }
        List<HR_Pin_Control__c> routes=[SELECT HR_Employee__c FROM HR_Pin_Control__c WHERE HR_Route__c=:reference WITH SYSTEM_MODE LIMIT :rowLimit];
        if (routes.isEmpty()) { return null; } Id employeeId=routes[0].HR_Employee__c;String active=HR_ConfigService.getText('ActiveEmployee');
        List<HR_Employee__c> people=[SELECT Id,HR_First_Name__c,HR_Last_Name__c,HR_Shift__c,HR_Pin_Hash__c FROM HR_Employee__c WHERE Id=:employeeId AND HR_Branch__c=:siteId AND HR_Status__c=:active WITH SYSTEM_MODE LIMIT :rowLimit FOR UPDATE];
        if (people.isEmpty()) { return null; }
        List<HR_Pin_Control__c> controls=[SELECT HR_Locked_Until__c FROM HR_Pin_Control__c WHERE HR_Employee__c=:employeeId AND HR_Route__c=:reference WITH SYSTEM_MODE LIMIT :rowLimit FOR UPDATE];
        if (controls.isEmpty() || (controls[0].HR_Locked_Until__c!=null && controls[0].HR_Locked_Until__c>stamp) || !HR_PinService.matchesVerifier(people[0].HR_Pin_Hash__c,pin)) { return null; }
        return people[0];
    }
    private static void updateDevice(HR_Kiosk_Device__c device,Datetime stamp,Integer failures,Datetime lockedUntil) {
        Boolean seenDue=device.HR_Last_Seen__c==null || stamp>=device.HR_Last_Seen__c.addSeconds(Integer.valueOf(HR_ConfigService.getText('TabletSeenSeconds')));
        Decimal previous=device.HR_Failures__c==null?0:device.HR_Failures__c;
        if (!seenDue && previous==failures && device.HR_Locked_Until__c==lockedUntil) { return; }
        HR_Kiosk_Device__c change=new HR_Kiosk_Device__c(Id=device.Id,HR_Failures__c=failures,HR_Locked_Until__c=lockedUntil);
        if (seenDue) { change.HR_Last_Seen__c=stamp; }
        pendingWrite=change;pendingOperation=System.TriggerOperation.BEFORE_UPDATE;
        Database.update(new List<HR_Kiosk_Device__c>{change},true,AccessLevel.SYSTEM_MODE);
    }
    private static void audit(SObject record,Id deviceId,String action,Datetime stamp) {
        HR_Audit_Log__c entry=new HR_Audit_Log__c(HR_Object_Name__c=record.getSObjectType().getDescribe().getName(),HR_Record_Id__c=String.valueOf(record.Id),HR_Action__c=HR_ConfigService.getText(action),HR_Field_Changes_JSON__c=JSON.serialize(new Map<String,Object>{'device'=>deviceId}),HR_Executed_By__c=UserInfo.getUserId(),HR_Timestamp__c=stamp);
        pendingWrite=entry;pendingOperation=System.TriggerOperation.BEFORE_INSERT;
        Database.insert(new List<HR_Audit_Log__c>{entry},true,AccessLevel.SYSTEM_MODE);
    }
}