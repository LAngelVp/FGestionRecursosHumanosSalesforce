public with sharing class HR_DirectoryController {
    @AuraEnabled(cacheable=true)
    public static List<SObject> search(String surname, Id departmentId) {
        String prefix = String.isBlank(surname) ? '' : surname.trim();
        prefix = prefix.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_') + '%';
        return read(departmentId == null ? 'Directory' : 'DirectoryDepartment',
            new Map<String,Object>{'prefix' => prefix, 'departmentId' => departmentId});
    }

    @AuraEnabled(cacheable=true)
    public static List<SObject> chart() {
        return read('OrgChart', null);
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String,Object>> directory(String text, Id departmentId, Id positionId, String status, Boolean hierarchy) {
        String needle = String.isBlank(text) ? null : '%' + text.trim().replace('\\','\\\\').replace('%','\\%').replace('_','\\_') + '%';
        List<SObject> employees = read('EnterpriseDirectory',new Map<String,Object>{'needle'=>needle,'dept'=>departmentId,'position'=>positionId,'stage'=>String.isBlank(status)?null:status});
        return decorate(employees,hierarchy);
    }
    @AuraEnabled(cacheable=true) public static Map<String,Object> page(String text,Id departmentId,Id positionId,String status,Boolean byLevel,Id managerId,Id afterId){
        if((afterId!=null&&afterId.getSObjectType()!=HR_Employee__c.SObjectType)||(managerId!=null&&managerId.getSObjectType()!=HR_Employee__c.SObjectType)){throw HR_Operations.problem(System.Label.HR_EMP_ERR_DIRECTORY);}
        String needle=String.isBlank(text)?null:'%'+text.trim().replace('\\','\\\\').replace('%','\\%').replace('_','\\_')+'%';
        String plan=byLevel==true?'DirectoryLevel':'DirectoryPage';
        List<SObject> rows=read(plan,new Map<String,Object>{'needle'=>needle,'dept'=>departmentId,'position'=>positionId,'stage'=>String.isBlank(status)?null:status,'manager'=>managerId,'cursor'=>afterId});
        Integer ceiling=HR_ConfigService.queryLimit(HR_Query_Config__mdt.getInstance(plan).Query_Limit__c);if(ceiling<2){throw HR_Exception.invalidConfig();}
        Boolean more=rows.size()==ceiling;if(more){rows.remove(rows.size()-1);}Id cursor=more&&!rows.isEmpty()?rows[rows.size()-1].Id:null;
        return new Map<String,Object>{'rows'=>decorate(rows,false),'afterId'=>cursor};
    }
    private static List<Map<String,Object>> decorate(List<SObject> employees,Boolean hierarchy){
        Set<Id> departments=new Set<Id>(), positions=new Set<Id>(), managers=new Set<Id>(), employeesIds=new Set<Id>();
        for (SObject entry : employees) {
            HR_Employee__c employee=(HR_Employee__c)entry;
            departments.add(employee.HR_Department__c); positions.add(employee.HR_Position__c); managers.add(employee.HR_Manager__c); employeesIds.add(employee.Id);
        }
        Map<Id,String> units=names('EnterpriseDepartments',departments), jobs=names('EnterprisePositions',positions), leaders=names('EnterpriseManagers',managers);
        Map<Id,Integer> counts=new Map<Id,Integer>();
        if (hierarchy==true && !employeesIds.isEmpty()) {
            List<SObject> reports=HR_PayrollData.window('EnterpriseReports',new Map<String,Object>{'ids'=>employeesIds});
            for (SObject entry : reports) { Id parent=((HR_Employee__c)entry).HR_Manager__c; counts.put(parent,(counts.containsKey(parent)?counts.get(parent):0)+1); }
        }
        List<Map<String,Object>> result=new List<Map<String,Object>>();
        String filePath=HR_ConfigService.getText('PdfDownloadPath');
        for (SObject entry : employees) {
            HR_Employee__c employee=(HR_Employee__c)entry;
            result.add(new Map<String,Object>{'Id'=>employee.Id,'fullName'=>displayName(employee),'code'=>employee.HR_Employee_Code__c,'photo'=>String.isBlank(employee.HR_Photo_File_Id__c)?null:filePath+employee.HR_Photo_File_Id__c,
                'department'=>units.get(employee.HR_Department__c),'position'=>jobs.get(employee.HR_Position__c),'manager'=>leaders.get(employee.HR_Manager__c),
                'managerId'=>employee.HR_Manager__c,'email'=>employee.HR_Email__c,'modality'=>employee.HR_Work_Modality__c,'hired'=>employee.HR_Hire_Date__c,
                'status'=>employee.HR_Status__c,'reports'=>counts.containsKey(employee.Id)?counts.get(employee.Id):0});
        }
        return result;
    }

    private static String displayName(HR_Employee__c employee) {
        List<String> parts=new List<String>();
        if (String.isNotBlank(employee.HR_First_Name__c)) { parts.add(employee.HR_First_Name__c); }
        if (String.isNotBlank(employee.HR_Last_Name__c)) { parts.add(employee.HR_Last_Name__c); }
        return parts.isEmpty()?employee.Name:String.join(parts,' ');
    }

    @AuraEnabled(cacheable=true) public static Map<String,Object> filters() {
        List<SObject> units=read('EnterpriseUnitOptions',null),jobs=read('EnterpriseJobOptions',null);
        return new Map<String,Object>{'units'=>units,'jobs'=>jobs,
            'moreUnits'=>units.size()>=HR_Query_Config__mdt.getInstance('EnterpriseUnitOptions').Query_Limit__c,
            'moreJobs'=>jobs.size()>=HR_Query_Config__mdt.getInstance('EnterpriseJobOptions').Query_Limit__c};
    }

    private static Map<Id,String> names(String plan,Set<Id> ids) {
        ids.remove(null); Map<Id,String> result=new Map<Id,String>();
        if (!ids.isEmpty()) {
            List<SObject> found=read(plan,new Map<String,Object>{'ids'=>ids});
            for (SObject entry : found) { result.put(entry.Id,entry instanceof HR_Employee__c?displayName((HR_Employee__c)entry):(String)entry.get('Name')); }
        }
        return result;
    }

    private static List<SObject> read(String plan, Map<String,Object> bindings) {
        try {
            return HR_DynamicSelector.executeQuery(plan, bindings);
        } catch (HR_Exception failure) {
            throw new AuraHandledException(System.Label.HR_EMP_ERR_DIRECTORY);
        }
    }
}