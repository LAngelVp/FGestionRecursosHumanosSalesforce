if (!FeatureManagement.checkPermission('HR_Manage_Enterprise')) { throw HR_Exception.invalidConfig(); }
String prefix=HR_ConfigService.getText('SeedPrefix');
List<String> departmentNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedDepartments'),List<String>.class);
List<String> positionNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedPositions'),List<String>.class);
List<String> firstNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedFirstNames'),List<String>.class);
List<String> lastNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedLastNames'),List<String>.class);
List<Decimal> salaries=(List<Decimal>)JSON.deserialize(HR_ConfigService.getText('SeedSalaries'),List<Decimal>.class);
List<Integer> units=(List<Integer>)JSON.deserialize(HR_ConfigService.getText('SeedPositionDepartments'),List<Integer>.class);
List<Integer> managers=(List<Integer>)JSON.deserialize(HR_ConfigService.getText('SeedManagers'),List<Integer>.class);
List<String> shiftNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedShiftNames'),List<String>.class);
List<Integer> hours=(List<Integer>)JSON.deserialize(HR_ConfigService.getText('SeedShiftHours'),List<Integer>.class);
List<String> courseNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedCourses'),List<String>.class);
List<String> candidateNames=(List<String>)JSON.deserialize(HR_ConfigService.getText('SeedCandidates'),List<String>.class);
Map<String,Object> options=(Map<String,Object>)JSON.deserializeUntyped(HR_ConfigService.getText('SeedOptions'));
Set<String> departmentKeys=new Set<String>(),positionKeys=new Set<String>(),employeeKeys=new Set<String>(),emails=new Set<String>();
for(Integer index=0;index<departmentNames.size();index++){departmentKeys.add(prefix+'-D'+index);}
for(Integer index=0;index<positionNames.size();index++){positionKeys.add(prefix+'-P'+index);}
for(Integer index=0;index<firstNames.size();index++){employeeKeys.add(prefix+'-E'+index);}
for(Integer index=0;index<candidateNames.size();index++){emails.add(prefix+'-C'+index+'@'+options.get('domain'));}
List<SObject> departments=HR_DynamicSelector.executeQuery('SeedDepartmentsByCode',new Map<String,Object>{'keys'=>departmentKeys});
List<SObject> positions=HR_DynamicSelector.executeQuery('SeedPositionsByCode',new Map<String,Object>{'keys'=>positionKeys});
List<SObject> staff=HR_DynamicSelector.executeQuery('SeedStaffByCode',new Map<String,Object>{'keys'=>employeeKeys});
List<SObject> shifts=HR_DynamicSelector.executeQuery('SeedShiftsByName',new Map<String,Object>{'keys'=>shiftNames});
List<SObject> courses=HR_DynamicSelector.executeQuery('SeedCoursesByName',new Map<String,Object>{'keys'=>courseNames});
List<SObject> periods=HR_DynamicSelector.executeQuery('SeedPeriodByName',new Map<String,Object>{'key'=>options.get('period')});
List<SObject> vacancies=HR_DynamicSelector.executeQuery('SeedVacancyByName',new Map<String,Object>{'key'=>options.get('vacancy')});
List<SObject> candidates=HR_DynamicSelector.executeQuery('SeedCandidatesByEmail',new Map<String,Object>{'keys'=>emails});
List<SObject> linked=HR_DynamicSelector.executeQuery('MyEmployee',new Map<String,Object>{'actor'=>UserInfo.getUserId()});
if (!departments.isEmpty()) {
    Set<Id> ids=new Map<Id,SObject>(staff).keySet(); Boolean ownsDemo=false;
    for(SObject item:staff){HR_Employee__c emp=(HR_Employee__c)item;if(emp.HR_Employee_Code__c==prefix+'-E0' && emp.HR_User__c==UserInfo.getUserId()){ownsDemo=true;}}
    if (!ownsDemo || linked.size()!=1 || departments.size()!=departmentNames.size() || positions.size()!=positionNames.size() || staff.size()!=firstNames.size() || shifts.size()!=shiftNames.size() || courses.size()!=courseNames.size() || candidates.size()!=candidateNames.size() || periods.size()!=1 || vacancies.size()!=1) {throw HR_Exception.invalidConfig();}
    if (HR_DynamicSelector.executeQuery('SeedContractsByStaff',new Map<String,Object>{'ids'=>ids}).size()!=ids.size() || HR_DynamicSelector.executeQuery('SeedBalancesByStaff',new Map<String,Object>{'ids'=>ids}).size()!=ids.size() || HR_DynamicSelector.executeQuery('SeedReview',new Map<String,Object>{'cycle'=>options.get('cycle'),'ids'=>ids}).size()!=1 || HR_DynamicSelector.executeQuery('SeedApplications',new Map<String,Object>{'opening'=>vacancies[0].Id}).size()!=candidateNames.size()) {throw HR_Exception.invalidConfig();}
} else {
    if (!linked.isEmpty() || !positions.isEmpty() || !staff.isEmpty() || !shifts.isEmpty() || !courses.isEmpty() || !periods.isEmpty() || !vacancies.isEmpty() || !candidates.isEmpty()) {throw HR_Exception.invalidConfig();}
    Savepoint checkpoint=Database.setSavepoint();
    try {
        Date today=Date.today();String active=HR_ConfigService.getText('ActiveEmployee'),published=HR_ConfigService.getText('CoursePublished'),draft=HR_ConfigService.getText('ContractDraft');
        for(Integer index=0;index<departmentNames.size();index++){departments.add(new HR_Department__c(Name=departmentNames[index],HR_Code__c=prefix+'-D'+index));}
        HR_PayrollData.write(departments,true);
        for(Integer index=0;index<positionNames.size();index++){positions.add(new HR_Position__c(Name=positionNames[index],HR_Code__c=prefix+'-P'+index,HR_Department__c=departments[units[index]].Id));}
        HR_PayrollData.write(positions,true);
        for(Integer index=0;index<shiftNames.size();index++){shifts.add(new HR_Shift__c(Name=shiftNames[index],HR_Start_Time__c=Time.newInstance(hours[index*2],0,0,0),HR_End_Time__c=Time.newInstance(hours[index*2+1],0,0,0),HR_Work_Days__c=(String)options.get('workdays'),HR_Tolerance_Minutes__c=0));}
        HR_PayrollData.write(shifts,true);
        for(Integer index=0;index<firstNames.size();index++){staff.add(new HR_Employee__c(HR_Employee_Code__c=prefix+'-E'+index,HR_First_Name__c=firstNames[index],HR_Last_Name__c=lastNames[index],HR_Email__c=prefix+'-E'+index+'@'+options.get('domain'),HR_Department__c=departments[units[index]].Id,HR_Position__c=positions[index].Id,HR_Shift__c=shifts[Math.mod(index,shifts.size())].Id,HR_User__c=index==0?UserInfo.getUserId():null,HR_Hire_Date__c=today.addYears(-1),HR_Current_Salary__c=salaries[index],HR_Status__c=active));}
        HR_PayrollData.write(staff,true);List<SObject> hierarchy=new List<SObject>(),contracts=new List<SObject>(),balances=new List<SObject>();
        for(Integer index=0;index<staff.size();index++){
            Id employee=staff[index].Id;if(managers[index]>=0){hierarchy.add(new HR_Employee__c(Id=employee,HR_Manager__c=staff[managers[index]].Id));}
            contracts.add(new HR_Contract__c(HR_Employee__c=employee,HR_Start_Date__c=today,HR_Contract_Type__c=(String)options.get('contract'),HR_Base_Salary__c=salaries[index],HR_Status__c=draft));
            balances.add(new HR_Vacation_Balance__c(HR_Employee__c=employee,HR_Key__c=HR_Operations.key(employee,today.year()),HR_Period_Year__c=today.year(),HR_Entitled_Days__c=Decimal.valueOf(String.valueOf(options.get('days'))),HR_Taken_Days__c=0,HR_Expiration_Date__c=Date.newInstance(today.year()+1,1,1).addDays(-1)));
        }
        HR_PayrollData.write(hierarchy,false);HR_PayrollData.write(contracts,true);HR_PayrollData.write(balances,true);
        periods.add(new HR_Payroll_Period__c(Name=(String)options.get('period'),HR_Frequency__c=(String)options.get('frequency'),HR_Country_Code__c=HR_ConfigService.getText('AnnualCountry'),HR_Start_Date__c=today.toStartOfMonth(),HR_End_Date__c=today,HR_Payment_Date__c=today,HR_Status__c=HR_ConfigService.getText('PayOpen')));HR_PayrollData.write(periods,true);
        for(String name:courseNames){courses.add(new HR_Training_Course__c(Name=name,HR_Status__c=published,HR_Start_Date__c=today,HR_Max_Capacity__c=Decimal.valueOf(String.valueOf(options.get('capacity')))));}HR_PayrollData.write(courses,true);
        vacancies.add(new HR_Job_Requisition__c(Name=(String)options.get('vacancy'),HR_Position__c=positions[positions.size()-1].Id,HR_Department__c=departments[units[units.size()-1]].Id,HR_Hiring_Manager__c=UserInfo.getUserId(),HR_Openings__c=1));HR_PayrollData.write(vacancies,true);
        for(Integer index=0;index<candidateNames.size();index++){candidates.add(new HR_Candidate__c(HR_Full_Name__c=candidateNames[index],HR_Email__c=prefix+'-C'+index+'@'+options.get('domain')));}HR_PayrollData.write(candidates,true);
        List<SObject> applications=new List<SObject>();for(SObject candidate:candidates){applications.add(new HR_Application__c(HR_Candidate__c=candidate.Id,HR_Job_Requisition__c=vacancies[0].Id));}HR_PayrollData.write(applications,true);
        HR_TalentService.saveReview(new HR_Performance_Review__c(HR_Employee__c=staff[staff.size()-1].Id,HR_Cycle_Name__c=(String)options.get('cycle'),HR_Review_Type__c=(String)options.get('type'),HR_Period_Start__c=today.toStartOfMonth(),HR_Period_End__c=today),new List<String>{(String)options.get('goal')},false);
    }catch(Exception failure){Database.rollback(checkpoint);throw failure;}finally{Database.releaseSavepoint(checkpoint);}
}