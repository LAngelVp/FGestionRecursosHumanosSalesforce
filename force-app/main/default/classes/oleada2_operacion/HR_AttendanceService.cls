public with sharing class HR_AttendanceService {
    @AuraEnabled(cacheable=true) public static List<SObject> history() {
        return HR_DynamicSelector.executeQuery('EnterpriseAttendance',new Map<String,Object>{'employeeId'=>HR_Operations.identity().Id});
    }
    @TestVisible private static Datetime testClock;
    private static Datetime nowValue() { return testClock == null ? System.now() : testClock; }
    @AuraEnabled(cacheable=true) public static Boolean requiresLocation(){
        Id site=HR_Operations.identity().HR_Branch__c;if(site==null){return false;}
        List<SObject> rows=HR_DynamicSelector.executeQuery('BranchById',new Map<String,Object>{'branchId'=>site});
        if(rows.isEmpty() || !((HR_Branch__c)rows[0]).HR_Is_Active__c){throw HR_Operations.problem(System.Label.HR_ASI_ERR_BRANCH);}HR_Branch__c branch=(HR_Branch__c)rows[0];return HR_PolicyService.policy('PolicyTimes',branch.HR_Country__c).HR_Geo_Enabled__c && branch.HR_Geo_Location__Latitude__s!=null;
    }
    public static String classify(Datetime stamp,Datetime start,HR_Policy_Config__c policy){return HR_PolicyService.token(stamp<=start?'ontime':stamp<=start.addMinutes(policy.HR_Tolerance_Minutes__c.intValue())?'tolerance':stamp<=start.addMinutes(policy.HR_Absence_Cutoff_Minutes__c.intValue())?'late':'absent');}

    @AuraEnabled
    public static Id checkIn(Decimal latitude, Decimal longitude) {
        HR_Employee__c employee = HR_Operations.identity();
        HR_Branch__c site=HR_Geofence.check(employee.HR_Branch__c,null,latitude,longitude);
        HR_Attendance_Log__c mark=opening(employee,site,shiftFor(employee),HR_PolicyService.policy('PolicyTimes',site?.HR_Country__c),latitude,longitude,nowValue());
        HR_Operations.save(mark,System.Label.HR_ASI_ERR_MARK);return mark.Id;
    }
    private static HR_Shift__c shiftFor(HR_Employee__c employee){
        List<SObject> shifts = HR_DynamicSelector.executeQuery('ShiftById', new Map<String,Object>{'shiftId' => employee.HR_Shift__c});
        if(shifts.isEmpty()){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}return (HR_Shift__c)shifts[0];
    }
    public static HR_Attendance_Log__c opening(HR_Employee__c employee,HR_Branch__c site,HR_Shift__c shift,HR_Policy_Config__c policy,Decimal latitude,Decimal longitude,Datetime stamp) {
        if(shift==null || (latitude==null)!=(longitude==null)){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}
        TimeZone tz=site==null || String.isBlank(site.HR_Timezone__c)?UserInfo.getTimeZone():TimeZone.getTimeZone(site.HR_Timezone__c);
        Datetime wall=stamp.addSeconds(tz.getOffset(stamp)/1000);Date workDate=wall.dateGMT();
        if (shift.HR_Start_Time__c > shift.HR_End_Time__c && wall.timeGMT() <= shift.HR_End_Time__c) { workDate = workDate.addDays(-1); }
        Datetime start = Datetime.newInstanceGMT(workDate, shift.HR_Start_Time__c);
        if (shift.HR_Tolerance_Minutes__c == null || shift.HR_Tolerance_Minutes__c < 0 || String.isBlank(shift.HR_Work_Days__c)
                || !shift.HR_Work_Days__c.split(';').contains(start.formatGMT('u'))) { throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK); }
        HR_Attendance_Log__c mark = new HR_Attendance_Log__c(HR_Employee__c = employee.Id, HR_Date__c = workDate, HR_Check_In__c = stamp,
            HR_Key__c = HR_Operations.key(employee.Id, workDate), HR_Open_Key__c = String.valueOf(employee.Id),
            HR_Status__c = classify(wall,start,policy),
            HR_Source__c = HR_ConfigService.getText('AttendanceSource'), HR_Geo_Location__Latitude__s = latitude, HR_Geo_Location__Longitude__s = longitude);
        return mark;
    }

    @AuraEnabled
    public static Id checkOut() {
        return checkOutAt(null,null);
    }
    @AuraEnabled public static Id checkOutAt(Decimal latitude,Decimal longitude){
        HR_Employee__c employee=HR_Operations.identity();HR_Geofence.check(employee.HR_Branch__c,null,latitude,longitude);return exitMark(employee).Id;
    }
    private static HR_Attendance_Log__c exitMark(HR_Employee__c employee){
        List<SObject> open = HR_DynamicSelector.lockRows('OpenAttendance', new Map<String,Object>{'key' => String.valueOf(employee.Id)});
        Datetime stamp = nowValue();
        if (open.isEmpty() || stamp < ((HR_Attendance_Log__c) open[0]).HR_Check_In__c) { throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK); }
        HR_Attendance_Log__c current=(HR_Attendance_Log__c)open[0];
        if(current.HR_Lunch_Out__c!=null && (current.HR_Lunch_In__c==null || stamp<current.HR_Lunch_In__c)){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}
        HR_Attendance_Log__c change = new HR_Attendance_Log__c(Id = open[0].Id, HR_Open_Key__c = null, HR_Check_Out__c = stamp);
        HR_CommercialAttendance.overtime(employee,current,change);
        HR_Operations.save(change, System.Label.HR_ASI_ERR_MARK);change.HR_Status__c=((HR_Attendance_Log__c)open[0]).HR_Status__c;return change;
    }
    private static void authorizeKiosk(){if(!FeatureManagement.checkPermission('HR_Run_Kiosk')){throw HR_Operations.problem(System.Label.HR_APR_ERR_DECISION);}}
    @AuraEnabled(cacheable=true) public static Map<String,Object> kioskBranches(Id afterId){
        authorizeKiosk();
        List<SObject> rows=HR_DynamicSelector.executeQuery('KioskBranches',new Map<String,Object>{'active'=>true,'cursor'=>afterId});
        Set<String> nations=new Set<String>();for(SObject row:rows){nations.add(HR_PolicyService.country(((HR_Branch__c)row).HR_Country__c));}Map<String,HR_Policy_Config__c> policies=HR_PolicyService.policies('PolicyTimes',nations);
        List<Map<String,Object>> options=new List<Map<String,Object>>();for(SObject row:rows){HR_Branch__c site=(HR_Branch__c)row;options.add(new Map<String,Object>{'id'=>site.Id,'name'=>site.Name,'gps'=>policies.get(HR_PolicyService.country(site.HR_Country__c)).HR_Geo_Enabled__c && site.HR_Geo_Location__Latitude__s!=null});}
        Id cursor=!rows.isEmpty() && rows.size()==HR_Query_Config__mdt.getInstance('KioskBranches').Query_Limit__c?rows[rows.size()-1].Id:null;
        return new Map<String,Object>{'branches'=>options,'afterId'=>cursor,'maxLength'=>HR_PayrollData.amount('PinMaxLength')};
    }
    @AuraEnabled public static Map<String,Object> kiosk(String pin,Id branchId,Decimal latitude,Decimal longitude){
        authorizeKiosk();if(branchId==null){throw HR_Operations.problem(System.Label.HR_ASI_ERR_BRANCH);}
        HR_Employee__c employee=HR_PinService.identifyAt(pin,HR_PolicyService.siteCountry(branchId));
        if(employee==null){return new Map<String,Object>{'error'=>HR_PinService.kioskLocked?System.Label.HR_ASI_ERR_LOCKED:System.Label.HR_ASI_ERR_PIN};}
        HR_Branch__c site=HR_Geofence.check(employee.HR_Branch__c,branchId,latitude,longitude);
        return advance(employee,site,latitude,longitude,true);
    }
    @AuraEnabled public static Map<String,Object> selfPunch(Decimal latitude,Decimal longitude){HR_Employee__c employee=HR_Operations.identity();return advance(employee,HR_Geofence.check(employee.HR_Branch__c,null,latitude,longitude),latitude,longitude,false);}
    private static Map<String,Object> advance(HR_Employee__c employee,HR_Branch__c site,Decimal latitude,Decimal longitude,Boolean kioskSource){
        Datetime stamp=nowValue();HR_Shift__c shift=shiftFor(employee);HR_Policy_Config__c policy=HR_PolicyService.policy('PolicyTimes',site?.HR_Country__c);
        HR_Attendance_Log__c opening=opening(employee,site,shift,policy,latitude,longitude,stamp);
        List<SObject> rows=HR_DynamicSelector.lockRows('KioskDay',new Map<String,Object>{'key'=>opening.HR_Key__c});
        Transition next=transition(opening,rows.isEmpty()?null:(HR_Attendance_Log__c)rows[0],shift,policy,stamp,kioskSource);
        HR_Operations.save(next.mark,System.Label.HR_ASI_ERR_MARK);
        return new Map<String,Object>{'name'=>String.join(new List<String>{employee.HR_First_Name__c,employee.HR_Last_Name__c},' ').trim(),'event'=>next.label,'at'=>stamp,'zone'=>String.isBlank(site?.HR_Timezone__c)?UserInfo.getTimeZone().getID():site.HR_Timezone__c};
    }
    public class Transition {
        public HR_Attendance_Log__c mark;
        public String label;
        private Transition(HR_Attendance_Log__c entry,String eventName){mark=entry;label=eventName;}
    }
    public static Transition transition(HR_Attendance_Log__c opening,HR_Attendance_Log__c current,HR_Shift__c shift,HR_Policy_Config__c policy,Datetime stamp,Boolean kioskSource){
        if(current==null){opening.HR_Four_Required__c=true;if(kioskSource){opening.HR_Source__c=HR_ConfigService.getText('KioskSource');}return new Transition(opening,System.Label.HR_ASI_LBL_ENTRY);}
        if(current.HR_Check_Out__c!=null){throw HR_Operations.problem(System.Label.HR_ASI_ERR_CLOSED);}
        if(current.HR_Check_In__c==null || stamp<current.HR_Check_In__c || (current.HR_Lunch_Out__c==null && current.HR_Lunch_In__c!=null)){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}
        HR_Attendance_Log__c mark=new HR_Attendance_Log__c(Id=current.Id);
        if(current.HR_Lunch_Out__c==null){mark.HR_Lunch_Out__c=stamp;return new Transition(mark,System.Label.HR_ASI_LBL_LUNCH_OUT);}
        if(stamp<current.HR_Lunch_Out__c){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}
        if(current.HR_Lunch_In__c==null){mark.HR_Lunch_In__c=stamp;mark.HR_Lunch_Excess__c=stamp>current.HR_Lunch_Out__c.addMinutes(policy.HR_Max_Lunch_Minutes__c.intValue());return new Transition(mark,System.Label.HR_ASI_LBL_LUNCH_IN);}
        if(stamp<current.HR_Lunch_In__c){throw HR_Operations.problem(System.Label.HR_ASI_ERR_MARK);}mark.HR_Check_Out__c=stamp;mark.HR_Open_Key__c=null;
        HR_CommercialAttendance.applyOvertime(shift,current,mark);return new Transition(mark,System.Label.HR_ASI_LBL_EXIT);
    }
}