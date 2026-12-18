public with sharing class HR_EmployeeFiles {
    private static Id photoTarget;
    private static String photoVersion;
    @AuraEnabled(cacheable=true) public static Map<String,Object> settings(){return new Map<String,Object>{'max'=>bytesLimit('UploadMaxBytes'),'photoMax'=>bytesLimit('PhotoMaxBytes'),'pages'=>HR_PayrollData.amount('CvPages'),'path'=>HR_ConfigService.getText('PdfDownloadPath')};}
    private static Integer bytesLimit(String key){HR_System_Config__mdt item=HR_System_Config__mdt.getInstance(key);if(item==null || !item.Is_Active__c || item.Numeric_Value__c==null || item.Numeric_Value__c<=0){throw HR_Exception.invalidConfig();}return item.Numeric_Value__c.intValue();}
    public static void authorize(){if(!FeatureManagement.checkPermission('HR_Manage_Enterprise')){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}}
    public static Blob validated(String name,String data,Boolean imageOnly,Boolean pdfOnly){
        Integer maximum=bytesLimit(imageOnly?'PhotoMaxBytes':'UploadMaxBytes');
        if(String.isBlank(name) || name.length()>HR_Dossier_Item__c.HR_Title__c.getDescribe().getLength() || name.contains('/') || name.contains('\\') || String.isBlank(data) || data.length()>4*((maximum+2)/3)){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}
        String ext=name.substringAfterLast('.').toLowerCase();Boolean pdf=ext=='pdf' && data.startsWith('JVBERi0'),png=ext=='png' && data.startsWith('iVBORw0KGgo'),jpg=(ext=='jpg' || ext=='jpeg') && data.startsWith('/9j/');
        if(!(pdf || png || jpg) || (imageOnly && pdf) || (pdfOnly && !pdf)){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}
        try{Blob result=EncodingUtil.base64Decode(data);if(result.size()>maximum){throw HR_Exception.invalidConfig();}return result;}catch(Exception invalid){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}
    }
    public static void protectPhoto(HR_Employee__c employee,HR_Employee__c previous){
        if(photoTarget!=null && employee.Id==photoTarget){employee.HR_Photo_File_Id__c=photoVersion;}
        else if(employee.HR_Photo_File_Id__c!=(previous==null?null:previous.HR_Photo_File_Id__c)){employee.addError(System.Label.HR_EMP_ERR_FILE);}
    }
    @AuraEnabled public static String uploadPhoto(Id employeeId,String name,String data){authorize();Blob photo=validated(name,data,true,false);
        List<SObject> staff=HR_DynamicSelector.lockRows('OperationEmployee',new Map<String,Object>{'employeeId'=>employeeId});if(staff.isEmpty()){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}
        Savepoint checkpoint=Database.setSavepoint();try{
            ContentVersion version=new ContentVersion(Title=name,PathOnClient=name,FirstPublishLocationId=employeeId,VersionData=photo,SharingPrivacy='N');HR_PayrollData.write(new List<SObject>{version},true);
            photoTarget=employeeId;photoVersion=String.valueOf(version.Id);HR_Operations.save(new HR_Employee__c(Id=employeeId),System.Label.HR_EMP_ERR_FILE);
            HR_PayrollData.evidence(staff[0],'AuditUpdate');return HR_ConfigService.getText('PdfDownloadPath')+version.Id;
        }catch(Exception failure){Database.rollback(checkpoint);throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}finally{photoTarget=null;photoVersion=null;Database.releaseSavepoint(checkpoint);}
    }
    @AuraEnabled public static Id upload(Id parentId,String category,String name,String data){authorize();Blob file=validated(name,data,false,false);
        Set<String> valid=new Set<String>();for(Schema.PicklistEntry choice:HR_Dossier_Item__c.HR_Category__c.getDescribe().getPicklistValues()){if(choice.isActive()){valid.add(choice.getValue());}}
        if(!valid.contains(category) || parentId==null){throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}HR_Dossier_Item__c item=new HR_Dossier_Item__c(HR_Title__c=name,HR_Category__c=category);
        if(parentId.getSObjectType()==HR_Employee__c.SObjectType){if(HR_DynamicSelector.executeQuery('EmployeeById',new Map<String,Object>{'employeeId'=>parentId}).isEmpty()){throw HR_Exception.invalidConfig();}item.HR_Employee__c=parentId;}
        else if(parentId.getSObjectType()==HR_Contract__c.SObjectType){List<SObject> contracts=HR_DynamicSelector.executeQuery('ContractOwner',new Map<String,Object>{'recordId'=>parentId});if(contracts.isEmpty()){throw HR_Exception.invalidConfig();}item.HR_Contract__c=parentId;item.HR_Employee__c=((HR_Contract__c)contracts[0]).HR_Employee__c;}
        else{throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}
        Savepoint checkpoint=Database.setSavepoint();try{HR_PayrollData.write(new List<SObject>{item},true);
            ContentVersion version=new ContentVersion(Title=name,PathOnClient=name,VersionData=file,FirstPublishLocationId=item.Id,HR_Dossier_Category__c=category,SharingPrivacy='N');HR_PayrollData.write(new List<SObject>{version},true);
            HR_PayrollData.write(new List<SObject>{new HR_Dossier_Item__c(Id=item.Id,HR_Version_Id__c=String.valueOf(version.Id))},false);HR_PayrollData.evidence(item,'AuditCreate');return item.Id;
        }catch(Exception failure){Database.rollback(checkpoint);throw HR_Operations.problem(System.Label.HR_EMP_ERR_FILE);}finally{Database.releaseSavepoint(checkpoint);}
    }
    @AuraEnabled(cacheable=true) public static List<Map<String,Object>> documents(Id parentId,String category){
        List<Map<String,Object>> result=new List<Map<String,Object>>();if(parentId==null){return result;}
        Boolean contract=parentId.getSObjectType()==HR_Contract__c.SObjectType;if(!contract && parentId.getSObjectType()!=HR_Employee__c.SObjectType){throw HR_Exception.invalidConfig();}
        if(!HR_Dossier_Item__c.SObjectType.getDescribe().isAccessible()){return result;}
        List<SObject> rows=HR_DynamicSelector.executeQuery(contract?'ContractDocuments':'EmployeeDocuments',new Map<String,Object>{'parentId'=>parentId,'category'=>String.isBlank(category)?null:category});Set<Id> ids=new Set<Id>();
        for(SObject row:rows){String v=((HR_Dossier_Item__c)row).HR_Version_Id__c;if(v!=null){ids.add((Id)v);}}
        Map<Id,SObject> files=ids.isEmpty()?new Map<Id,SObject>():new Map<Id,SObject>(HR_DynamicSelector.executeQuery('EnterpriseFiles',new Map<String,Object>{'ids'=>ids}));String path=HR_ConfigService.getText('PdfDownloadPath');
        for(SObject row:rows){HR_Dossier_Item__c item=(HR_Dossier_Item__c)row;ContentVersion v=(ContentVersion)files.get((Id)item.HR_Version_Id__c);if(v!=null){result.add(new Map<String,Object>{'Id'=>item.Id,'title'=>item.HR_Title__c,'category'=>item.HR_Category__c,'document'=>v.ContentDocumentId,'url'=>path+v.Id});}}
        return result;
    }
}