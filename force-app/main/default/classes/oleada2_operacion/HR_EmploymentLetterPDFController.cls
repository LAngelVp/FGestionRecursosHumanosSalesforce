public with sharing class HR_EmploymentLetterPDFController {
    public HR_Employee__c employee {get;private set;}
    public HR_Policy_Config__c company {get;private set;}
    public String position {get;private set;}
    public String department {get;private set;}
    public Boolean includeSalary {get;private set;}
    public Decimal salary {get;private set;}
    public HR_EmploymentLetterPDFController(){
        employee=HR_CoreDocuments.employee(HR_CoreDocuments.pageEmployee());company=HR_CoreDocuments.brand(employee);
        position=HR_CoreDocuments.related('CorePosition',employee.HR_Position__c);department=HR_CoreDocuments.related('CoreDepartment',employee.HR_Department__c);
        includeSalary=ApexPages.currentPage().getParameters().get('salary')=='true';if(includeSalary){salary=HR_CoreDocuments.salary(employee.Id);}
    }
}