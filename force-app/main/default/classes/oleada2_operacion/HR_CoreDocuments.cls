public with sharing class HR_CoreDocuments {
    @TestVisible private static Blob testPdf;
    public static HR_Employee__c employee(Id employeeId){
        HR_TeamOperations.authorize(employeeId);
        List<SObject> rows=HR_DynamicSelector.executeQuery('CoreEmployee',new Map<String,Object>{'entry'=>employeeId});
        if(rows.isEmpty()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}return (HR_Employee__c)rows[0];
    }
    public static Id pageEmployee(){
        String raw=ApexPages.currentPage().getParameters().get('id');Id employeeId;
        try{employeeId=(Id)raw;}catch(Exception invalid){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        if(employeeId==null || employeeId.getSObjectType()!=HR_Employee__c.SObjectType){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}return employeeId;
    }
    public static HR_Policy_Config__c brand(HR_Employee__c employee){
        String primary=HR_VacationRuleService.primary();
        if(employee.HR_Branch__c!=null){List<SObject> sites=HR_DynamicSelector.executeQuery('PolicySites',new Map<String,Object>{'ids'=>new Set<Id>{employee.HR_Branch__c}});
            if(sites.isEmpty()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}String nation=((HR_Branch__c)sites[0]).HR_Country__c;
            if(String.isNotBlank(nation) && nation!=primary){HR_Policy_Config__c local=HR_PolicyService.policy('F8Brand',nation);if(local.Id!=null){return local;}}}
        return HR_PolicyService.policy('F8Brand',primary);
    }
    public static String related(String plan,Id entry){
        if(entry==null){return null;}List<SObject> rows=HR_DynamicSelector.executeQuery(plan,new Map<String,Object>{'entry'=>entry});return rows.isEmpty()?null:(String)rows[0].get('Name');
    }
    public static Decimal salary(Id employeeId){
        if(!HR_Employee__c.HR_Current_Salary__c.getDescribe().isAccessible()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}
        List<SObject> rows=HR_DynamicSelector.executeQuery('CoreLetterSalary',new Map<String,Object>{'entry'=>employeeId});
        if(rows.isEmpty()){throw HR_Operations.problem(System.Label.HR_CORE_ERR_ACCESS);}return ((HR_Employee__c)rows[0]).HR_Current_Salary__c;
    }
    @AuraEnabled public static String issue(Id employeeId,Id requestId,String kind,Boolean includeSalary,Boolean email){
        if(!new Set<String>{'letter','assets'}.contains(kind) || email==null || (kind!='letter' && includeSalary==true)){throw HR_ServiceRequestService.invalid();}
        if(requestId!=null){HR_Service_Request__c request=HR_ServiceRequestService.byId(requestId,false);
            if(request.HR_Employee__c!=employeeId || request.HR_Status__c!=HR_ServiceRequestService.state('yes') || request.HR_Request_Type__c!=HR_ServiceRequestService.state('letter') || kind!='letter'){throw HR_ServiceRequestService.invalid();}}
        HR_Employee__c subject=employee(employeeId);
        if(includeSalary==true){salary(employeeId);}if(email && String.isBlank(subject.HR_Email__c)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_MAIL);}
        Boolean letter=kind=='letter';PageReference page=letter?Page.HR_EmploymentLetterPDF:Page.HR_AssetReceiptPDF;
        page.getParameters().put('id',String.valueOf(employeeId));page.getParameters().put('salary',String.valueOf(includeSalary==true));
        Blob content=Test.isRunningTest()?testPdf:page.getContentAsPDF();if(content==null || content.size()==0){throw HR_Operations.problem(System.Label.HR_CORE_ERR_MAIL);}
        subject=employee(employeeId);if(includeSalary==true){salary(employeeId);}
        String title=letter?System.Label.HR_CORE_HDR_LETTER:System.Label.HR_CORE_HDR_RECEIPT;
        Savepoint checkpoint=Database.setSavepoint();try{
            String download;
            if(email){if(String.isBlank(subject.HR_Email__c)){throw HR_Operations.problem(System.Label.HR_CORE_ERR_MAIL);}
                Messaging.EmailFileAttachment attachment=new Messaging.EmailFileAttachment();attachment.setFileName(title+'.pdf');attachment.setContentType('application/pdf');attachment.setBody(content);
                Messaging.SingleEmailMessage mail=HR_TeamOperations.email(subject,title);mail.setPlainTextBody(System.Label.HR_CORE_MSG_BODY);mail.setFileAttachments(new List<Messaging.EmailFileAttachment>{attachment});HR_TeamOperations.sendDocument(mail,subject);
            }else{
                ContentVersion file=new ContentVersion(Title=title,PathOnClient=title+'.pdf',VersionData=content,SharingPrivacy='P');HR_Operations.save(file,System.Label.HR_CORE_ERR_MAIL);
                download=HR_ConfigService.getText('PdfDownloadPath')+file.Id;
            }
            HR_AuditService.append(new List<SObject>{new HR_Audit_Log__c(HR_Object_Name__c=HR_Employee__c.SObjectType.getDescribe().getName(),HR_Record_Id__c=String.valueOf(employeeId),HR_Action__c=HR_ConfigService.getText('AuditCreate'),HR_Executed_By__c=UserInfo.getUserId(),HR_Timestamp__c=System.now(),HR_Field_Changes_JSON__c=JSON.serialize(new Map<String,Object>{'document'=>kind,'delivery'=>email?'email':'download','request'=>requestId}))});
            return download;
        }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
    }
}