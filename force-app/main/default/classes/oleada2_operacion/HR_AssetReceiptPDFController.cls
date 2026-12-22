public with sharing class HR_AssetReceiptPDFController {
    public HR_Employee__c employee {get;private set;}
    public HR_Policy_Config__c company {get;private set;}
    public List<HR_Asset_Assignment__c> assets {get;private set;}
    public HR_AssetReceiptPDFController(){
        employee=HR_CoreDocuments.employee(HR_CoreDocuments.pageEmployee());company=HR_CoreDocuments.brand(employee);assets=new List<HR_Asset_Assignment__c>();
        for(SObject item:HR_ServiceRequestService.window('CoreAssets',new Map<String,Object>{'entry'=>employee.Id,'stage'=>(String)HR_PolicyService.settings('LifecycleRules').get('asset')})){assets.add((HR_Asset_Assignment__c)item);}
    }
}