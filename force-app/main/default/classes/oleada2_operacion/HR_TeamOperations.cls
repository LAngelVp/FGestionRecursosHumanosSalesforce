public with sharing class HR_TeamOperations {
    @TestVisible private static Blob testPdf;
    public static Id mailingLeave {get;private set;}
    public static String delivery(String name){return (String)HR_PolicyService.settings('DeliveryTokens').get(name);}
    public static void authorize(Id employee){if(employee==null){throw denied();}if(FeatureManagement.checkPermission('HR_Manage_Enterprise')){return;}if(!new Map<Id,SObject>(HR_VacationService.beneficiaries()).containsKey(employee)){throw denied();}}
    public static AuraHandledException denied(){return HR_Operations.problem(System.Label.HR_EMP_ERR_MAIL);}
    @AuraEnabled(cacheable=true) public static Map<String,Object> metrics(Id recordId){
        if(recordId==null){throw denied();}Map<Schema.SObjectType,String> supported=new Map<Schema.SObjectType,String>{HR_Branch__c.SObjectType=>'Branch',HR_Department__c.SObjectType=>'Department',HR_Position__c.SObjectType=>'Position',HR_Shift__c.SObjectType=>'Shift'};String groupName=supported.get(recordId.getSObjectType());if(groupName==null){throw denied();}Map<String,Object> binds=new Map<String,Object>{'id'=>recordId,'active'=>HR_ConfigService.getText('ActiveEmployee')};Map<String,Object> result=new Map<String,Object>{'staff'=>HR_PayrollData.window('CountStaff'+groupName,binds).size()};if(groupName=='Branch' || groupName=='Department'){result.put('related',HR_PayrollData.window(groupName=='Branch'?'CountUnits':'CountJobs',binds).size());}return result;
    }
    @AuraEnabled(cacheable=true) public static Id latestContract(Id employeeId){authorize(employeeId);List<SObject> rows=HR_DynamicSelector.executeQuery('EmployeeContract',new Map<String,Object>{'employee'=>employeeId});return rows.isEmpty()?null:rows[0].Id;}
    @AuraEnabled(cacheable=true) public static List<SObject> salaries(Id employeeId){if(!HR_Salary_History__c.HR_New_Salary__c.getDescribe().isAccessible() || !HR_Salary_History__c.HR_Previous_Salary__c.getDescribe().isAccessible()){return new List<SObject>();}return HR_DynamicSelector.executeQuery('SalaryTimeline',new Map<String,Object>{'employee'=>employeeId});}
    public static HR_Employee__c recipient(Id employee){List<SObject> staff=HR_DynamicSelector.executeQuery('DeliveryEmployee',new Map<String,Object>{'employee'=>employee});if(staff.isEmpty()){throw denied();}return (HR_Employee__c)staff[0];}
    public static void allowMail(HR_Employee__c employee){if(String.isBlank(employee.HR_Email__c) || !HR_PolicyService.policy('PolicyFlow',HR_PolicyService.siteCountry(employee.HR_Branch__c)).HR_Notify_Email__c){throw denied();}}
    @AuraEnabled(cacheable=true) public static Map<String,Object> dashboard(Id employeeId,Date monthStart){
        return dashboardData(employeeId,monthStart,true,true);
    }
    @AuraEnabled(cacheable=true) public static Map<String,Object> commercialDashboard(Id employeeId,Date monthStart){
        Map<String,Boolean> modules=HR_PolicyService.moduleFlags();return dashboardData(employeeId,monthStart,modules.get('attendance'),modules.get('payroll'));
    }
    private static Map<String,Object> dashboardData(Id employeeId,Date monthStart,Boolean attendance,Boolean payroll){
        Id employee=employeeId==null?HR_Operations.identity().Id:employeeId;authorize(employee);Date first=(monthStart==null?Date.today():monthStart).toStartOfMonth();
        List<SObject> marks=attendance?HR_PayrollData.window('TeamMonth',new Map<String,Object>{'employee'=>employee,'start'=>first,'finish'=>first.addMonths(1).addDays(-1)}):new List<SObject>();Integer count=0,tardy=0;for(SObject row:marks){HR_Attendance_Log__c mark=(HR_Attendance_Log__c)row;if(mark.HR_Check_In__c!=null){count++;}if(mark.HR_Status__c==HR_PolicyService.token('late')){tardy++;}}
        List<SObject> balance=HR_DynamicSelector.executeQuery('EnterpriseBalance',new Map<String,Object>{'key'=>HR_Operations.key(employee,Date.today().year())});List<SObject> leaves=HR_DynamicSelector.executeQuery('TeamLeaves',new Map<String,Object>{'employee'=>employee});
        String lastReceipt;if(payroll){List<SObject> actor=HR_DynamicSelector.executeQuery('DeliveryActor',new Map<String,Object>{'actor'=>UserInfo.getUserId()});if(!actor.isEmpty() && actor[0].Id==employee){List<SObject> files=HR_DynamicSelector.executeQuery('EnterprisePayslips',new Map<String,Object>{'employeeKey'=>String.valueOf(employee),'latest'=>true});if(!files.isEmpty()){lastReceipt=((ContentVersion)files[0]).Title;}}}
        return new Map<String,Object>{'employee'=>employee,'attendance'=>attendance,'payroll'=>payroll,'marks'=>marks,'days'=>count,'tardies'=>tardy,'balance'=>balance.isEmpty()?0:((HR_Vacation_Balance__c)balance[0]).HR_Available_Days__c,'leaves'=>leaves,'lastReceipt'=>lastReceipt,'tokens'=>HR_PolicyService.settings('PolicyTokens'),'approved'=>HR_ConfigService.getText('ApprovedStage'),'pdf'=>HR_ConfigService.getText('LeavePdfPath')};
    }
    @AuraEnabled public static void sendLeave(Id requestId){
        List<SObject> rows=HR_DynamicSelector.executeQuery('DeliveryLeave',new Map<String,Object>{'requestId'=>requestId});if(rows.isEmpty()){throw denied();}HR_Leave_Request__c leave=(HR_Leave_Request__c)rows[0];authorize(leave.HR_Employee__c);if(leave.HR_Status__c!=HR_ConfigService.getText('ApprovedStage')){throw denied();}HR_Employee__c employee=recipient(leave.HR_Employee__c);allowMail(employee);
        PageReference page=Page.HR_LeaveRequestPDF;page.getParameters().put('id',String.valueOf(leave.Id));Blob pdf=Test.isRunningTest()?testPdf:page.getContentAsPDF();if(pdf==null){throw denied();}Messaging.EmailFileAttachment attachment=new Messaging.EmailFileAttachment();attachment.setFileName(leave.Name+'.pdf');attachment.setContentType('application/pdf');attachment.setBody(pdf);Messaging.SingleEmailMessage mail=email(employee,System.Label.HR_VAC_HDR_PDF);mail.setFileAttachments(new List<Messaging.EmailFileAttachment>{attachment});sendDocument(mail,employee);mailingLeave=leave.Id;try{HR_Operations.save(new HR_Leave_Request__c(Id=leave.Id),System.Label.HR_EMP_ERR_MAIL);HR_PayrollData.evidence(leave,'AuditUpdate');}finally{mailingLeave=null;}
    }
    public static Messaging.SingleEmailMessage email(HR_Employee__c employee,String title){Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();mail.setToAddresses(new List<String>{employee.HR_Email__c});mail.setSaveAsActivity(false);mail.setSubject(title);mail.setPlainTextBody(title);return mail;}
    public static void sendDocument(Messaging.SingleEmailMessage message,HR_Employee__c employee){
        Id sender=HR_PolicyService.verifiedSenderId(HR_CoreDocuments.brand(employee).HR_Sender_Email__c);
        if(sender!=null){message.setOrgWideEmailAddressId(sender);}
        send(message);
    }
    public static void send(Messaging.SingleEmailMessage message){for(Messaging.SendEmailResult result:Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{message},true)){if(!result.isSuccess()){throw denied();}}}
    @AuraEnabled public static Id requestReceipt(Id employeeId){authorize(employeeId);HR_Employee__c employee=recipient(employeeId);allowMail(employee);HR_Receipt_Dispatch__c request=new HR_Receipt_Dispatch__c(HR_Employee__c=employeeId,HR_Open_Key__c=String.valueOf(employeeId),HR_Status__c=delivery('pending'));HR_Operations.save(request,System.Label.HR_EMP_ERR_MAIL);HR_PayrollData.evidence(request,'AuditCreate');return request.Id;}
}